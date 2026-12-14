#!/usr/bin/env bash
# Uctan uca duman kapisi: GERCEK minepaint ikilisi Xvfb uzerinde, xdotool ile sentetik girdiyle kosulur.
#
# Kullanim:
#   scripts/app_smoke.sh [--ubsan] <ikili> [<asan-ikili>]
#   Ornek (xdotool yalniz nixpkgs'ten gelir; Xvfb /run/current-system/sw/bin'dedir):
#     nix-shell -p xdotool xorg.xwd --run "nix-shell --run 'bash scripts/app_smoke.sh build-verify/minepaint build-verify-asan/minepaint'"
#   (xorg.xwd yalniz (h) geri al piksel denetimi icindir; PATH'te xwd yoksa YALNIZ (h) atlanir, acik mesajla.)
#   <asan-ikili>: cmake -DMINEPAINT_SANITIZERS=ON ile (ASan + LeakSanitizer + UBSan) derlenmis ikinci ikili (scripts/verify.sh
#   onu ayri bir dizinde, birinciden SONRA derler). Sizinti/bellek iddialari (e), (f2), (g) onunla kosar:
#   LSAN_OPTIONS=suppressions=tests/lsan.supp (yalniz ucuncu taraf kutuphane cerceveleri); sizinti = sureç sifirdan farkli
#   cikar + stderr'de `LeakSanitizer`. <asan-ikili> verilmezse bu uc senaryo <ikili> ile kosar ve yalniz bellek iddiasi
#   atlanir (acik mesaj).
#   UBSan derlemesiyle (her `runtime error:` satiri kosuyu dusurur; bu kip yalniz UBSAN_OPTIONS ekler, denetim her
#   kipte acik):
#     nix-shell --run 'cmake -S . -B build-ubsan -DMINEPAINT_UBSAN=ON && cmake --build build-ubsan -j'
#     nix-shell -p xdotool xorg.xwd --run "nix-shell --run 'bash scripts/app_smoke.sh --ubsan build-ubsan/minepaint'"
#
# Xvfb ya da xdotool PATH'te yoksa ATLANIR (acik mesaj, cikis 0). Gercek HOME'a ve :0'a HIC dokunulmaz: her kosu kendi
# gecici HOME'unu kullanir (uygulama ~/.config/minepaint/session.conf yazar), Xvfb :90..:189 arasindaki bos bir
# ekranda baslatilir ve cikista (hata dahil) kapatilir. APP_SMOKE_KEEP=1 gecici dizini (HOME'lar, stderr) birakir.
#
# Senaryolar (her biri kesin iddialarla):
#  (a) ilk kosu: cizgiler + kenar cubugu tiklamalari + Escape -> rc=0, bos stderr, session.conf yazildi, .tmp yok
#  (b) ikinci kosu (a'nin dosyasini yukler, girdi yok) -> rc=0, bos stderr, dosya bayt bayt ayni
#  (c) bozuk oturum dosyasi (aralik disi renk, kotu kaydirici, bilinmeyen satir, negatif kaydirma, kotu swatch
#      indeksi): her `reason` ve `fallback` simgesi stderr'de TAM BIR KEZ (hem `reason=X fallback=Y` hem JSON
#      `"reason":"X"` bicimi kabul edilir), stderr'de baska satir yok, rc=0 ve cikista yazilan dosya varsayilanlarla
#      bayt bayt ayni (gecersiz degerler uygulanmadi). Ayni satirlar + 4096 satir tavanini asan dolgu: ek olarak
#      too_many_lines/ignore_rest ve load_truncated_earlier/keep_previous_file birer kez, dosya bayt bayt korunur
#  (c3) kalan satir retleri (swatch rengi, active_swatch, group, negatif brush, dock, bg) ve geri yuklemede katalogda
#       olmayan firca (session_restore brush_not_in_group): her ret tam bir kez, cikis dosyasi varsayilanlar
#  (c3b) eski oturumdaki `dockw N` satiri (dock genisligi artik sabit): UnknownLine reti tam bir kez, sonraki kayitta
#       dockw satiri yok
#  (c4) bos HOME: session_load ve session_save no_session_path tam birer kez, rc=0
#  (d) yazilamaz yapilandirma dizini: kayit hatasi (`open_tmp_failed`) tam bir kez loglanir, rc=0, onceki dosya
#      degismedi, `.tmp` kalmadi (root ise atlanir: izinler etkisiz)
#  (e) ASan + LeakSanitizer ikilisiyle hem girdisiz hem yogun girdili kosu: rc=0 (LeakSanitizer sizintida sifirdan farkli
#      cikar), stderr'de sanitizer tanisi yok ve stderr bos. Surec omurlu tablo yoktur, her sahip (canvas/firca/katman/
#      egri/rng/vurus arenalari, arayuz, girdi ve XI2 durumu) normal kapanista serbest birakilir (G25). Eski
#      MINEPAINT_MEMCHECK=1 `mem_live 0 0` iddiasinin yerini tutar. (f2) ekransiz acilisin erken cikisi da ayni ikiliyle
#      sizintisiz olmali.
#  (f) ekran yok (DISPLAY tanimsiz): yapilandirilmis basarisizlik satiri (JSON `"event":` ya da `event=`, ekran
#      adini anar) ve rc=1; (f2) ayni erken cikis ASan+LSan ikilisiyle: rc=1 ve sanitizer tanisi yok
#  (g) kabugun olay yollari (vurus, pan, tekerlek, bosluk, kenar cubugu ac/kapa, yeniden boyutlandirma;
#      input_loop_shell) ASan + LeakSanitizer ikilisiyle: rc=0, stderr bos, oturum dosyasi yuklenir ve yazilir,
#      sanitizer tanisi yok. (Eski MINEPAINT_MEMCHECK=3 "yukleme/dongu/kayit tahsis cagrisi esit" iddiasi artik calisma
#      zamani sayaci DEGIL: scripts/check_tailcall.py T006 app_step/session_load/session_save'in cagri cizgesinde tahsis
#      eden cagri olmadigini statik kanitlar.) Kenar cubugu icerigi dahil (swatch, ton, renk alani, kaydirici, sifirla,
#      grup sekmeleri ve firca LISTESI)
#  (h) geri al / yinele piksel denetimi (xwd ile pencere goruntusu): vurus oncesi A, vurustan sonra B, `ctrl+z` sonrasi C,
#      `ctrl+shift+z` sonrasi D, Control'suz `z` sonrasi E. A != B (vurus gorunur), C == A bayt bayt (geri al), D == B
#      (yinele), E == D (Control'suz z islemsiz); rc=0, bos stderr. Her tusun ardindan birkac kare beklenir (uygulama her
#      karede yeniden cizer). xwd yoksa yalniz (h) atlanir.
#  (s) HiDPI olcegi (ozel ekranda `xrdb` ile `Xft.dpi: 192`, q = 8; taban cizgisi her senaryoda `Xft.dpi: 96`, q = 4):
#      (s1) q = 4'te kirmizi swatch tiklamasi (943, 65) ile q = 8'de AYNI mantiksal noktanin fiziksel karsiligi
#      (500 + 193 * 2, 65 * 2) = (886, 130) ayni oturum dosyasini yazar (girdi mantiksala dogru cevrilir); q = 8'de
#      eski fiziksel nokta (943, 65) baska bir hedefe duser (dosya farkli: olcek gercekten uygulandi); her kosu rc=0,
#      bos stderr (kabul edilen olcek log yazmaz). (s2) xwd varsa: bos tuvalde satir 100/300/500'de soldan ilk farkli
#      piksel q = 8'de x = 500 (fiziksel dock genisligi 250 * 8 / 4), q = 4'te x = 750.
#      (s3) ayarlar penceresi (xwd varsa ek olarak iki sayfanin goruntusu): ayni mantiksal pencere 600x360 (q = 4'te
#      fiziksel 600x360, q = 8'de 1200x720; panel kokeni mantiksal (20, 30)); ayar dugmesi, dock konumu SOL hucresi,
#      ARKA PLAN kategori hucresi ve renk alani mantiksal noktalarda (q = 8'de x2) tiklanir, Esc ile kapanir. Iddia: iki
#      kosu ayni oturum dosyasini yazar ve dosya varsayilandan dock (sol) ve arkaplan satirlarinda farklidir (SOL
#      tiklamasi dock'u degistirdi, ARKA PLAN sayfasi acildi: renk alani tiklamasi arkaplani degistirdi); q = 8'de
#      ayni tiklamalar mantiksal koordinatlarla (x2'siz) verilince dosya farklidir; her kosu rc=0, bos stderr. Sayfa
#      goruntuleri (xwd) iki sayfada farklidir. APP_SMOKE_KEEP=1 ile goruntuler s3_<q>_page<n>.xwd olarak kalir.
#  (k) dock onbellegi (xwd varsa; ui/render_gl.dats widgets_render_dock): pencere 1000x900, her arayuz degisikliginden
#      sonra goruntu X1, ardindan pencere boyutu gidis-donusu (1001x901 -> 1000x900; dock anahtarindaki yerlesim degisir,
#      onbellek her zaman yeniden kurulur) sonrasi X2. Iddia: X1 bir onceki X2'den farkli (degisiklik gorunur) ve X1 == X2
#      bayt bayt (onbellek bayat degil). Degisiklikler: (k4) q = 4'te kaydirici surukleme, ton cubugu, hex alani
#      duzenleme + yazma + Enter, grup sekmesi, firca listesi kaydirma, ayarlar penceresi acma, dock sola, ayarlar
#      kapatma; (k8) q = 8'de kaydirici surukleme, ayarlar acma ve Esc ile kapatma. Her kosu rc=0, bos stderr.
set -u

UBSAN=0
if [ "${1:-}" = "--ubsan" ]; then UBSAN=1; shift; fi
BIN="${1:-}"
ASAN_BIN="${2:-}"
if [ -z "$BIN" ]; then
  echo "kullanim: scripts/app_smoke.sh [--ubsan] <ikili> [<asan-ikili>]" >&2
  exit 2
fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_ASAN_ENV_APP: ASAN_OPTIONS + LSAN_OPTIONS (tests/lsan.supp)
if [ ! -x "$BIN" ]; then
  echo "app_smoke: HATA: ikili yok ya da calistirilamaz: $BIN" >&2
  exit 2
fi
BIN="$(cd "$(dirname "$BIN")" && pwd)/$(basename "$BIN")"
MEMCHECK_NOTE=""
if [ -n "$ASAN_BIN" ]; then
  if [ ! -x "$ASAN_BIN" ]; then
    echo "app_smoke: HATA: asan ikilisi yok ya da calistirilamaz: $ASAN_BIN" >&2
    exit 2
  fi
  ASAN_BIN="$(cd "$(dirname "$ASAN_BIN")" && pwd)/$(basename "$ASAN_BIN")"
else
  ASAN_BIN="$BIN"
  MEMCHECK_NOTE=" (ASan ikilisi verilmedi: sizinti iddiasi atlandi, yalniz rc/stderr)"
  echo "app_smoke: UYARI: <asan-ikili> verilmedi; (e), (f2), (g) sizinti denetimi OLMADAN kosar"
fi
missing=""
command -v Xvfb > /dev/null 2>&1 || missing="$missing Xvfb"
command -v xdotool > /dev/null 2>&1 || missing="$missing xdotool"
command -v xrdb > /dev/null 2>&1 || missing="$missing xrdb"
if [ -n "$missing" ]; then
  echo "app_smoke: ATLANDI: PATH'te yok:$missing"
  echo "  calistirmak icin: nix-shell -p xdotool xorg.xwd --run \"nix-shell --run 'bash scripts/app_smoke.sh $BIN'\""
  echo "  (Xvfb: /run/current-system/sw/bin/Xvfb)"
  exit 0
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-smoke.XXXXXX")"
XVFB_PID=""
APP_PID=""
cleanup() {
  if [ -n "$APP_PID" ]; then kill -9 "$APP_PID" 2> /dev/null; fi
  if [ -n "$XVFB_PID" ]; then kill "$XVFB_PID" 2> /dev/null; wait "$XVFB_PID" 2> /dev/null; fi
  chmod -R u+w "$WORK" 2> /dev/null
  if [ "${APP_SMOKE_KEEP:-0}" = "1" ]; then echo "app_smoke: calisma dizini korundu: $WORK"; else rm -rf "$WORK"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

total=0
fail=0
ok() { total=$((total + 1)); echo "ok   $1"; }
bad() { total=$((total + 1)); fail=$((fail + 1)); echo "FAIL $1"; }
note() { echo "     $1"; }

# HiDPI taban cizgisi: ozel ekranin kok RESOURCE_MANAGER ozelligi `Xft.dpi: <dpi>` (xrdb -load ozelligi tumden yazar).
# Xvfb'de bu ozellik yoktur; olmasa her kosu acilista ui_scale/xft_dpi_missing yazardi. Uygulama ozelligi XOpenDisplay
# aninda okur: degisiklik sonraki kosudan itibaren gecerlidir.
# Xvfb `-noreset` ile baslar: son istemci ayrilinca sunucu sifirlanip kok ozelliklerini (RESOURCE_MANAGER dahil)
# silmesin (olculdu: -noreset olmadan xrdb'nin yukledigi ozellik xrdb cikinca kaybolur).
load_xft_dpi() { printf 'Xft.dpi:\t%s\n' "$1" | DISPLAY="$SMOKE_DISPLAY" xrdb -nocpp -load - 2>> "$WORK/xrdb.log"; }

# --- Xvfb: :0 asla; kilit dosyasi olmayan ilk ekran ---
start_xvfb() {
  local n
  for n in $(seq 90 189); do
    if [ -e "/tmp/.X$n-lock" ] || [ -e "/tmp/.X11-unix/X$n" ]; then continue; fi
    Xvfb ":$n" -screen 0 1280x800x24 -nolisten tcp -noreset > "$WORK/xvfb.log" 2>&1 &
    XVFB_PID=$!
    local i
    for i in $(seq 50); do
      if ! kill -0 "$XVFB_PID" 2> /dev/null; then break; fi
      if DISPLAY=":$n" xdotool getdisplaygeometry > /dev/null 2>&1; then
        SMOKE_DISPLAY=":$n"
        load_xft_dpi 96 || return 1
        return 0
      fi
      sleep 0.1
    done
    kill "$XVFB_PID" 2> /dev/null
    wait "$XVFB_PID" 2> /dev/null
    XVFB_PID=""
  done
  return 1
}

SMOKE_DISPLAY=""
if ! start_xvfb; then
  echo "app_smoke: HATA: Xvfb baslatilamadi (:90..:189)"; cat "$WORK/xvfb.log" 2> /dev/null | head -n 5
  exit 1
fi
echo "app_smoke: ikili=$BIN ekran=$SMOKE_DISPLAY calisma=$WORK"

XDO() { DISPLAY="$SMOKE_DISPLAY" xdotool "$@" >> "$WORK/xdotool.log" 2>&1; }

# --- Girdi senaryolari ---
# Pencere 1000x600; kenar cubugu ACIK baslar (x 750..1000). Sag ustteki dugme (975, 25) onu kapatir/acar.
# Kenar cubugu koordinatlari (bugunku yerlesim): swatch satiri y=65 (x 835..970), ton cubugu y=123, renk alani
# 770..980 x 145..220, kaydiricilar y=256..466, firca gruplari y=527/553 (x 790..950).
stroke() { # stroke W x0 y0 dx dy adim
  local w="$1" x="$2" y="$3" dx="$4" dy="$5" k="$6" i
  XDO mousemove --window "$w" "$x" "$y"
  XDO mousedown 1
  for i in $(seq "$k"); do XDO mousemove --window "$w" $((x + i * dx)) $((y + i * dy)); done
  XDO mouseup 1
}
click() { XDO mousemove --window "$1" "$2" "$3"; XDO click 1; }

input_none() { sleep 0.5; }

input_basic() {
  local w="$1"
  stroke "$w" 120 150 12 4 20
  stroke "$w" 200 400 8 -6 25
  click "$w" 943 65          # kirmizi swatch (active_swatch + renk)
  click "$w" 897 527         # firca grubu
  click "$w" 900 286         # kaydirici (opaklik)
  stroke "$w" 500 100 -5 10 30
  click "$w" 975 25          # kenar cubugunu kapat
  sleep 0.3
  stroke "$w" 820 300 -6 3 20
  click "$w" 975 25          # tekrar ac
  sleep 0.2
}

input_heavy() {
  local w="$1" s
  for s in $(seq 30); do
    stroke "$w" $((60 + (s * 17) % 500)) $((60 + (s * 29) % 400)) $(((s % 7) - 3 + 6)) $(((s % 5) - 2)) 25
  done
  for s in $(seq 12); do click "$w" $((780 + (s * 23) % 200)) $((60 + s * 40)); done
  click "$w" 975 25
  sleep 0.3
  for s in $(seq 5); do stroke "$w" 800 $((80 + s * 60)) 5 2 20; done
  click "$w" 975 25
  sleep 0.2
}

# run_app ETIKET HOME GIRDI [ORTAM...]: pencere gelir, GIRDI uygulanir, Escape; cikis beklenir (15 s).
# Sonuc: $WORK/ETIKET.err, RUN_RC.
RUN_RC=0
run_app() {
  local tag="$1" home="$2" input="$3"
  shift 3
  local -a extra=("$@")
  local bin="${APP_BIN:-$BIN}"
  if [ "$UBSAN" -eq 1 ]; then extra+=("UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1"); fi
  if [ "$bin" = "$ASAN_BIN" ] && [ "$ASAN_BIN" != "$BIN" ]; then extra+=("${MP_ASAN_ENV_APP[@]}"); fi
  env DISPLAY="$SMOKE_DISPLAY" HOME="$home" "${extra[@]}" \
    "$bin" > "$WORK/$tag.out" 2> "$WORK/$tag.err" &
  APP_PID=$!
  local w="" i
  for i in $(seq 100); do
    w="$(DISPLAY="$SMOKE_DISPLAY" xdotool search --name '^MinePaint$' 2> /dev/null | head -n 1)"
    [ -n "$w" ] && break
    kill -0 "$APP_PID" 2> /dev/null || break
    sleep 0.1
  done
  if [ -n "$w" ]; then
    sleep 0.3
    "$input" "$w"
    XDO key --window "$w" Escape
  fi
  for i in $(seq 150); do
    kill -0 "$APP_PID" 2> /dev/null || break
    sleep 0.1
  done
  if kill -0 "$APP_PID" 2> /dev/null; then
    kill -9 "$APP_PID" 2> /dev/null
    wait "$APP_PID" 2> /dev/null
    RUN_RC=124
    echo "app_smoke: $tag: 15 s icinde cikmadi (oldurdu)" >> "$WORK/$tag.err"
  else
    wait "$APP_PID"
    RUN_RC=$?
  fi
  APP_PID=""
  if [ -z "$w" ] && [ "$RUN_RC" -eq 0 ]; then
    RUN_RC=125
    echo "app_smoke: $tag: pencere bulunamadi" >> "$WORK/$tag.err"
  fi
}

# UBSan / ASan tanisi her senaryoda hatadir.
sanitizer_clean() {
  if grep -Eq "runtime error:|AddressSanitizer|LeakSanitizer" "$WORK/$1.err"; then
    note "sanitizer tanisi:"; grep -E "runtime error:|Sanitizer" "$WORK/$1.err" | head -n 5 | sed 's/^/       /'
    return 1
  fi
  return 0
}

show_err() { head -n 8 "$WORK/$1.err" | sed 's/^/       stderr: /'; }

# Bir reason / fallback simgesinin sayisi: `reason=X` (sonra bosluk ya da satir sonu) ya da JSON `"reason":"X"`.
token_count() { # token_count ETIKET ANAHTAR DEGER
  grep -Ec -- "(^|[^a-z_])$2=$3([^a-z0-9_]|\$)|\"$2\":\"$3\"" "$WORK/$1.err"
}

conf_of() { echo "$1/.config/minepaint/session.conf"; }

new_home() { mkdir -p "$WORK/$1" && echo "$WORK/$1"; }

# ---------------------------------------------------------------------------------------------- (a)
HA="$(new_home home_a)"
run_app a "$HA" input_basic
if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/a.err" ] && [ -s "$(conf_of "$HA")" ] \
   && [ ! -e "$(conf_of "$HA").tmp" ] && sanitizer_clean a; then
  ok "(a) ilk kosu: rc=0, bos stderr, session.conf yazildi ($(wc -l < "$(conf_of "$HA")") satir)"
else
  bad "(a) ilk kosu: rc=$RUN_RC, stderr $(wc -l < "$WORK/a.err") satir, session.conf $([ -s "$(conf_of "$HA")" ] && echo var || echo YOK)"
  show_err a
fi

# ---------------------------------------------------------------------------------------------- (b)
if [ -s "$(conf_of "$HA")" ]; then
  cp "$(conf_of "$HA")" "$WORK/a_saved.conf"
  run_app b "$HA" input_none
  if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/b.err" ] && cmp -s "$WORK/a_saved.conf" "$(conf_of "$HA")" \
     && sanitizer_clean b; then
    ok "(b) ikinci kosu: rc=0, bos stderr, session.conf degismedi"
  else
    bad "(b) ikinci kosu: rc=$RUN_RC, stderr $(wc -l < "$WORK/b.err") satir"
    show_err b
    diff "$WORK/a_saved.conf" "$(conf_of "$HA")" | head -n 6 | sed 's/^/       diff: /'
  fi
else
  bad "(b) ikinci kosu: (a) dosya yazmadigi icin kosulamadi"
fi

# Varsayilan oturum: bos HOME, girdi yok -> cikista yazilan dosya = varsayilanlar.
HD="$(new_home home_defaults)"
run_app defaults "$HD" input_none
DEFAULTS="$WORK/defaults.conf"
if [ "$RUN_RC" -eq 0 ] && [ -s "$(conf_of "$HD")" ]; then
  cp "$(conf_of "$HD")" "$DEFAULTS"
else
  : > "$DEFAULTS"
fi

# (a) girdisinin uygulamaya ulastigi: kenar cubugu tiklamalari oturuma yansidi (dosya varsayilanlardan farkli).
if [ -s "$DEFAULTS" ] && [ -s "$WORK/a_saved.conf" ]; then
  if cmp -s "$DEFAULTS" "$WORK/a_saved.conf"; then
    bad "(a) girdi: kenar cubugu tiklamalari oturuma yansimadi (dosya varsayilanlarla ayni; girdi ulasmiyor ya da yerlesim degisti)"
  else
    ok "(a) girdi: kenar cubugu tiklamalari oturuma yansidi ($(diff "$DEFAULTS" "$WORK/a_saved.conf" | grep -c '^>') satir farkli)"
  fi
fi

# ---------------------------------------------------------------------------------------------- (c)
if [ -s "$DEFAULTS" ] && grep -q '^group ' "$DEFAULTS"; then
  HC="$(new_home home_c)"
  mkdir -p "$HC/.config/minepaint"
  filler="$(grep -m 1 '^group ' "$DEFAULTS")"   # gecerli VE varsayilan satir: dolgu durumu degistirmez
  bad_lines() {
    echo "color 2.0 0.5 0.5"
    echo "opaque 50.0"
    echo "this is not a session line"
    echo "scroll -3"
    echo "swatch 99 0.1 0.1 0.1"
  }
  # (c1) tavan altinda: 5 ret, kayit izinli -> cikista yazilan dosya varsayilanlar (gecersiz degerler uygulanmadi).
  { bad_lines; for _ in $(seq 10); do echo "$filler"; done; } > "$(conf_of "$HC")"
  run_app c "$HC" input_none
  c_ok=1
  [ "$RUN_RC" -eq 0 ] || { c_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
  for pair in color_out_of_range:default_color slider_out_of_range:slider_default unknown_line:ignore_line \
              scroll_out_of_range:scroll_top swatch_index_out_of_range:default_swatch; do
    r="${pair%%:*}"; f="${pair##*:}"
    nr="$(token_count c reason "$r")"; nf="$(token_count c fallback "$f")"
    if [ "$nr" -ne 1 ] || [ "$nf" -ne 1 ]; then
      c_ok=0; note "reason=$r: $nr kez, fallback=$f: $nf kez (beklenen 1/1)"
    fi
  done
  nlines="$(grep -c . "$WORK/c.err")"
  [ "$nlines" -eq 5 ] || { c_ok=0; note "stderr $nlines satir (beklenen tam 5 ret satiri)"; }
  cmp -s "$DEFAULTS" "$(conf_of "$HC")" || { c_ok=0; note "cikista yazilan dosya varsayilanlardan farkli"; diff "$DEFAULTS" "$(conf_of "$HC")" | head -n 6 | sed 's/^/       diff: /'; }
  sanitizer_clean c || c_ok=0
  # (c2) okuma tavani 4096 satir: 5 bozuk + 4091 dolgu = 4096; ardindan 10 fazla satir -> too_many_lines ve cikista
  # kayit bastirilir (load_truncated_earlier): dosyanin okunmayan kismi korunur, dosya bayt bayt ayni.
  { bad_lines; for _ in $(seq 4101); do echo "$filler"; done; } > "$(conf_of "$HC")"
  cp "$(conf_of "$HC")" "$WORK/c2_before.conf"
  run_app c2 "$HC" input_none
  [ "$RUN_RC" -eq 0 ] || { c_ok=0; note "c2: rc=$RUN_RC (beklenen 0)"; }
  for pair in too_many_lines:ignore_rest load_truncated_earlier:keep_previous_file; do
    r="${pair%%:*}"; f="${pair##*:}"
    nr="$(token_count c2 reason "$r")"; nf="$(token_count c2 fallback "$f")"
    if [ "$nr" -ne 1 ] || [ "$nf" -ne 1 ]; then
      c_ok=0; note "c2: reason=$r: $nr kez, fallback=$f: $nf kez (beklenen 1/1)"
    fi
  done
  nlines="$(grep -c . "$WORK/c2.err")"
  [ "$nlines" -eq 7 ] || { c_ok=0; note "c2: stderr $nlines satir (beklenen 5 ret + too_many_lines + load_truncated_earlier = 7)"; }
  cmp -s "$WORK/c2_before.conf" "$(conf_of "$HC")" || { c_ok=0; note "c2: tavanda kesilen dosya cikista degisti"; }
  sanitizer_clean c2 || c_ok=0
  if [ "$c_ok" -eq 1 ]; then
    ok "(c) bozuk oturum: 5 ret simgesi tam birer kez, varsayilanlar korundu; tavanda kesilen dosya: too_many_lines + load_truncated_earlier birer kez, dosya korundu; rc=0"
  else
    bad "(c) bozuk oturum"
    show_err c
    show_err c2
  fi
else
  bad "(c) bozuk oturum: varsayilan oturum dosyasi uretilemedi (rc=$RUN_RC)"
  show_err defaults
fi

# ---------------------------------------------------------------------------------------------- (c3)
# (c) disinda kalan satir retleri (ui/session.dats) + geri yukleme reti: her reason/fallback cifti TAM bir kez
# (startup_brush iki retin ortak fallback'idir: 2), stderr'de baska satir yok, rc=0, cikista yazilan dosya varsayilanlar.
if [ -s "$DEFAULTS" ]; then
  HC3="$(new_home home_c3)"
  mkdir -p "$HC3/.config/minepaint"
  {
    echo "swatch 3 2.0 0.1 0.1"
    echo "active_swatch 99"
    echo "group 99"
    echo "brush -5"
    echo "dock 7"
    echo "bg 2.0 0.5 0.5"
    echo "brush 60000"
  } > "$(conf_of "$HC3")"
  run_app c3 "$HC3" input_none
  c_ok=1
  [ "$RUN_RC" -eq 0 ] || { c_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
  for pair in swatch_color_out_of_range:default_swatch:1 active_swatch_out_of_range:no_active_swatch:1 \
              group_out_of_range:group_classic:1 brush_index_negative:startup_brush:2 \
              dock_side_out_of_range:dock_right:1 background_out_of_range:default_background:1 \
              brush_not_in_group:startup_brush:2; do
    r="${pair%%:*}"; rest="${pair#*:}"; f="${rest%%:*}"; nf_want="${rest##*:}"
    nr="$(token_count c3 reason "$r")"; nf="$(token_count c3 fallback "$f")"
    if [ "$nr" -ne 1 ] || [ "$nf" -ne "$nf_want" ]; then
      c_ok=0; note "reason=$r: $nr kez, fallback=$f: $nf kez (beklenen 1/$nf_want)"
    fi
  done
  [ "$(grep -c '"event":"session_restore"' "$WORK/c3.err")" -eq 1 ] || { c_ok=0; note "session_restore satiri tam bir kez degil"; }
  nlines="$(grep -c . "$WORK/c3.err")"
  [ "$nlines" -eq 7 ] || { c_ok=0; note "stderr $nlines satir (beklenen 7)"; }
  cmp -s "$DEFAULTS" "$(conf_of "$HC3")" || { c_ok=0; note "cikista yazilan dosya varsayilanlardan farkli"; diff "$DEFAULTS" "$(conf_of "$HC3")" | head -n 6 | sed 's/^/       diff: /'; }
  sanitizer_clean c3 || c_ok=0
  if [ "$c_ok" -eq 1 ]; then
    ok "(c3) kalan satir retleri (swatch rengi, active_swatch, group, negatif brush, dock, bg) ve brush_not_in_group: her ret tam bir kez, varsayilanlar korundu, rc=0"
  else
    bad "(c3) kalan satir retleri"
    show_err c3
  fi
else
  bad "(c3) kalan satir retleri: varsayilan oturum dosyasi yok"
fi

# ---------------------------------------------------------------------------------------------- (c3b)
# Dock genisligi sabittir (DOCK_W): eski oturumlardaki `dockw N` satiri artik tanimsiz satirdir -> mevcut UnknownLine ret
# yolu (unknown_line / ignore_line) TAM bir kez, baska satir yok, rc=0; cikista yazilan dosya varsayilanlar ve `dockw` yok.
if [ -s "$DEFAULTS" ]; then
  HC3B="$(new_home home_c3b)"
  mkdir -p "$HC3B/.config/minepaint"
  echo "dockw 400" > "$(conf_of "$HC3B")"
  run_app c3b "$HC3B" input_none
  c_ok=1
  [ "$RUN_RC" -eq 0 ] || { c_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
  nr="$(token_count c3b reason unknown_line)"; nf="$(token_count c3b fallback ignore_line)"
  { [ "$nr" -eq 1 ] && [ "$nf" -eq 1 ]; } || { c_ok=0; note "unknown_line: $nr kez, ignore_line: $nf kez (beklenen 1/1)"; }
  nlines="$(grep -c . "$WORK/c3b.err")"
  [ "$nlines" -eq 1 ] || { c_ok=0; note "stderr $nlines satir (beklenen tam 1 ret satiri)"; }
  grep -q '^dockw' "$(conf_of "$HC3B")" && { c_ok=0; note "cikista yazilan dosyada dockw satiri var"; }
  cmp -s "$DEFAULTS" "$(conf_of "$HC3B")" || { c_ok=0; note "cikista yazilan dosya varsayilanlardan farkli"; diff "$DEFAULTS" "$(conf_of "$HC3B")" | head -n 6 | sed 's/^/       diff: /'; }
  sanitizer_clean c3b || c_ok=0
  if [ "$c_ok" -eq 1 ]; then
    ok "(c3b) eski dockw satiri: UnknownLine reti tam bir kez, sonraki kayitta dockw yok, rc=0"
  else
    bad "(c3b) eski dockw satiri"
    show_err c3b
  fi
else
  bad "(c3b) eski dockw satiri: varsayilan oturum dosyasi yok"
fi

# ---------------------------------------------------------------------------------------------- (c4)
# Bos HOME: oturum yolu kurulamaz -> session_load no_session_path/defaults ve session_save no_session_path/
# session_not_saved TAM birer kez, stderr'de baska satir yok, rc=0.
run_app c4 "" input_none
c_ok=1
[ "$RUN_RC" -eq 0 ] || { c_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
[ "$(grep -c '"event":"session_load".*"reason":"no_session_path","fallback":"defaults"' "$WORK/c4.err")" -eq 1 ] \
  || { c_ok=0; note "session_load no_session_path/defaults tam bir kez degil"; }
[ "$(grep -c '"event":"session_save".*"reason":"no_session_path","fallback":"session_not_saved"' "$WORK/c4.err")" -eq 1 ] \
  || { c_ok=0; note "session_save no_session_path/session_not_saved tam bir kez degil"; }
[ "$(grep -c . "$WORK/c4.err")" -eq 2 ] || { c_ok=0; note "stderr $(grep -c . "$WORK/c4.err") satir (beklenen 2)"; }
sanitizer_clean c4 || c_ok=0
if [ "$c_ok" -eq 1 ]; then
  ok "(c4) bos HOME: session_load ve session_save no_session_path birer kez, rc=0"
else
  bad "(c4) bos HOME"
  show_err c4
fi

# ---------------------------------------------------------------------------------------------- (d)
if [ "$(id -u)" = "0" ]; then
  echo "atla (d) yazilamaz dizin: root olarak kosuluyor (dizin izinleri etkisiz)"
elif [ -s "$DEFAULTS" ]; then
  HDD="$(new_home home_d)"
  mkdir -p "$HDD/.config/minepaint"
  # Varsayilandan farkli gecerli bir dosya: kayit basarili olsaydi icerik degisirdi (renk satiri).
  sed 's/^color .*/color 0.100000 0.200000 0.300000/' "$DEFAULTS" > "$(conf_of "$HDD")"
  cp "$(conf_of "$HDD")" "$WORK/d_before.conf"
  chmod 0555 "$HDD/.config/minepaint"
  run_app d "$HDD" input_basic
  chmod 0755 "$HDD/.config/minepaint"
  d_ok=1
  [ "$RUN_RC" -eq 0 ] || { d_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
  n="$(token_count d reason open_tmp_failed)"
  [ "$n" -eq 1 ] || { d_ok=0; note "reason=open_tmp_failed $n kez (beklenen 1)"; }
  n="$(token_count d fallback keep_previous_file)"
  [ "$n" -eq 1 ] || { d_ok=0; note "fallback=keep_previous_file $n kez (beklenen 1)"; }
  grep -q "session_save" "$WORK/d.err" || { d_ok=0; note "session_save olayi yok"; }
  nlines="$(grep -c . "$WORK/d.err")"
  [ "$nlines" -eq 1 ] || { d_ok=0; note "stderr $nlines satir (beklenen 1)"; }
  cmp -s "$WORK/d_before.conf" "$(conf_of "$HDD")" || { d_ok=0; note "onceki dosya degisti"; }
  [ ! -e "$(conf_of "$HDD").tmp" ] || { d_ok=0; note ".tmp geride kaldi"; }
  sanitizer_clean d || d_ok=0
  if [ "$d_ok" -eq 1 ]; then
    ok "(d) yazilamaz dizin: kayit hatasi bir kez loglandi, onceki dosya korundu, .tmp yok, rc=0"
  else
    bad "(d) yazilamaz dizin"
    show_err d
  fi
else
  bad "(d) yazilamaz dizin: varsayilan oturum dosyasi yok"
fi

# ---------------------------------------------------------------------------------------------- (e)
# Bellek iddialari ASan + LeakSanitizer ikilisiyle (APP_BIN): sizinti = surecin sifirdan farkli cikisi + stderr'de
# `LeakSanitizer`; ucuncu taraf kutuphane sizintilari tests/lsan.supp ile bastirilir (yalniz gozlenen girdiler).
HE1="$(new_home home_e1)"
HE2="$(new_home home_e2)"
if [ -s "$DEFAULTS" ]; then
  mkdir -p "$HE1/.config/minepaint" "$HE2/.config/minepaint"
  cp "$DEFAULTS" "$(conf_of "$HE1")"
  cp "$DEFAULTS" "$(conf_of "$HE2")"
fi
APP_BIN="$ASAN_BIN"
run_app e_idle "$HE1" input_none
rc1=$RUN_RC
run_app e_heavy "$HE2" input_heavy
rc2=$RUN_RC
APP_BIN=""
if [ "$rc1" -eq 0 ] && [ "$rc2" -eq 0 ] && [ ! -s "$WORK/e_idle.err" ] && [ ! -s "$WORK/e_heavy.err" ] \
   && sanitizer_clean e_idle && sanitizer_clean e_heavy; then
  ok "(e) ASan+LSan: girdisiz ve yogun girdili kosu rc=0, stderr bos, sizinti/bellek hatasi yok$MEMCHECK_NOTE"
else
  bad "(e) ASan+LSan: rc=$rc1/$rc2, stderr $(wc -l < "$WORK/e_idle.err")/$(wc -l < "$WORK/e_heavy.err") satir (beklenen rc=0, bos stderr)"
  show_err e_idle
  show_err e_heavy
fi

# ---------------------------------------------------------------------------------------------- (f)
HF="$(new_home home_f)"
env -u DISPLAY -u WAYLAND_DISPLAY HOME="$HF" "$BIN" > "$WORK/f.out" 2> "$WORK/f.err" &
APP_PID=$!
for _ in $(seq 100); do kill -0 "$APP_PID" 2> /dev/null || break; sleep 0.1; done
if kill -0 "$APP_PID" 2> /dev/null; then kill -9 "$APP_PID" 2> /dev/null; fi
wait "$APP_PID"
rcf=$?
APP_PID=""
f_ok=1
[ "$rcf" -eq 1 ] || { f_ok=0; note "rc=$rcf (beklenen 1)"; }
grep -q . "$WORK/f.err" || { f_ok=0; note "stderr bos"; }
# Her satir yapilandirilmis (JSON nesnesi ya da event=...) olmali ve en az biri ekrani anmali.
if grep -v -E '^\{.*"event":"[a-z0-9_]+".*\}$|(^|[ :])event=[a-z0-9_]+' "$WORK/f.err" | grep -q .; then
  f_ok=0; note "yapilandirilmamis satir var"
fi
grep -Eqi '"event":"[a-z0-9_]*display[a-z0-9_]*"|event=[a-z0-9_]*display|"reason":"[a-z0-9_]*display|reason=[a-z0-9_]*display' "$WORK/f.err" \
  || { f_ok=0; note "ekran (display) olayi/nedeni yok"; }
[ "$(grep -c '"event":"x11_display","status":"failed","reason":"open_failed"' "$WORK/f.err")" -eq 1 ] \
  || { f_ok=0; note "x11_display/open_failed tam bir kez degil"; }
sanitizer_clean f || f_ok=0
if [ "$f_ok" -eq 1 ]; then
  ok "(f) ekran yok: yapilandirilmis basarisizlik, rc=1"
else
  bad "(f) ekran yok"
  show_err f
fi

# (f2) ekran yok + ASan/LSan ikilisi: erken (rc=1) cikis yolunda da sahipler birakilir (sizinti yok).
HF2="$(new_home home_f2)"
env -u DISPLAY -u WAYLAND_DISPLAY HOME="$HF2" "${MP_ASAN_ENV_APP[@]}" "$ASAN_BIN" > "$WORK/f2.out" 2> "$WORK/f2.err" &
APP_PID=$!
for _ in $(seq 100); do kill -0 "$APP_PID" 2> /dev/null || break; sleep 0.1; done
if kill -0 "$APP_PID" 2> /dev/null; then kill -9 "$APP_PID" 2> /dev/null; fi
wait "$APP_PID"
rcf2=$?
APP_PID=""
if [ "$rcf2" -eq 1 ] && sanitizer_clean f2; then
  ok "(f2) ekran yok + ASan/LSan ikilisi: rc=1, sizinti/bellek hatasi yok$MEMCHECK_NOTE"
else
  bad "(f2) ekran yok + ASan/LSan ikilisi: rc=$rcf2 (beklenen rc=1, sanitizer tanisi yok)"
  show_err f2
fi

# ---------------------------------------------------------------------------------------------- (g)
# Kabugun olay yollari: tuval vuruslari (sol tus), orta tus pan, tekerlek (tuvalde ve kenar cubugunda), bosluk tusu,
# kenar cubugu ac/kapa, yuzen dugme uzerinde gezinme, pencere yeniden boyutlandirma (ConfigureNotify; Xvfb XTEST
# aygitlari XI_DeviceChanged uretir: XI2 yeniden taramasi) ve kenar cubugu ICERIGI: swatch, ton cubugu ve renk alani
# (tik + surukleme), kaydirici, sifirla, firca grubu sekmeleri (ui/widgets.dats classify_click duz kayittir, tahsis
# yok) ve firca LISTESI tiklamalari (liste tekerlekle kaydirilarak birden cok firca, birden cok grupta): katalog
# yuklemesi set tablolarini X_apply'in yigin dizilerinde kurar (brushes/brush_helpers.hats), tahsis yapmaz.
# 1000x600 pencerede liste tek satirdir: satir 0 = y 568..584, kenar cubugu x 750..1000 (sekme t: x 766 + 54 (t mod 4),
# y 516 + 26 (t / 4)).
input_loop_shell() {
  local w="$1" s
  click "$w" 943 65          # swatch
  click "$w" 880 123         # ton cubugu
  stroke "$w" 850 123 6 0 10 # ton surukleme
  click "$w" 870 180         # renk alani (SV)
  stroke "$w" 800 160 8 3 10 # SV surukleme
  click "$w" 900 286         # kaydirici
  stroke "$w" 820 286 9 0 10 # kaydirici surukleme
  click "$w" 897 553         # firca grubu sekmesi (tanda)
  click "$w" 850 575         # firca listesi, ilk satir (katalog yuklemesi)
  XDO mousemove --window "$w" 850 575
  for s in $(seq 3); do XDO click 5; click "$w" 850 575; done   # liste kaydirilir, sonraki fircalar yuklenir
  click "$w" 790 527         # dieterle sekmesi
  click "$w" 850 575
  click "$w" 845 527         # classic sekmesi
  XDO mousemove --window "$w" 850 575
  for s in $(seq 2); do XDO click 5; click "$w" 850 575; done
  click "$w" 897 527         # deevad sekmesi
  click "$w" 850 575
  click "$w" 951 503         # sifirla
  for s in $(seq 20); do
    stroke "$w" $((60 + (s * 17) % 500)) $((60 + (s * 29) % 400)) $(((s % 7) - 3 + 6)) $(((s % 5) - 2)) 25
  done
  XDO mousemove --window "$w" 300 300
  XDO mousedown 2
  for s in $(seq 10); do XDO mousemove --window "$w" $((300 + s * 5)) $((300 + s * 3)); done
  XDO mouseup 2
  for s in $(seq 6); do XDO click 4; XDO click 5; done
  XDO mousemove --window "$w" 860 400
  for s in $(seq 6); do XDO click 5; done
  XDO keydown --window "$w" space
  stroke "$w" 200 200 4 4 10
  XDO keyup --window "$w" space
  click "$w" 975 25
  sleep 0.2
  XDO mousemove --window "$w" 990 15
  for s in $(seq 5); do stroke "$w" 800 $((80 + s * 60)) 5 2 20; done
  click "$w" 975 25
  XDO windowsize "$w" 820 520
  sleep 0.3
  stroke "$w" 100 100 9 5 25
  XDO windowsize "$w" 1000 600
  sleep 0.3
  stroke "$w" 300 300 -7 4 25
}
HG="$(new_home home_g)"
if [ -s "$DEFAULTS" ]; then
  mkdir -p "$HG/.config/minepaint"
  cp "$DEFAULTS" "$(conf_of "$HG")"
fi
APP_BIN="$ASAN_BIN"
run_app g "$HG" input_loop_shell
APP_BIN=""
saved=0
[ -s "$(conf_of "$HG")" ] && grep -q '^color ' "$(conf_of "$HG")" && [ ! -e "$(conf_of "$HG").tmp" ] && saved=1
if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/g.err" ] && [ "$saved" -eq 1 ] && sanitizer_clean g; then
  ok "(g) ASan+LSan: oturum yukleme + kabuk olay yollari + yeniden boyutlandirma + oturum kaydi: rc=0, stderr bos, oturum yazildi, sizinti/bellek hatasi yok$MEMCHECK_NOTE"
else
  bad "(g) ASan+LSan olay yollari: rc=$RUN_RC, stderr $(wc -l < "$WORK/g.err") satir, oturum yazildi=$saved"
  show_err g
fi

# ---------------------------------------------------------------------------------------------- (h)
# Geri al / yinele piksel denetimi: xwd (X11 pencere dokumu) ile dort goruntu + Control'suz z. xdotool `key --window`
# XSendEvent ile Control/Shift durum bitlerini olay icinde tasir (window/events.dats key_name_of bu bitleri cozer).
# Goruntuler ayni pencereden ayni boyutta alindigi icin baslik alanlari da ayni; bayt bayt karsilastirilir.
SNAP_WAIT=0.5   # bir tustan / vurustan sonra beklenen sure (uygulama kare dongusu: birkac yuz kare)
snap() { # snap W ETIKET
  sleep "$SNAP_WAIT"
  DISPLAY="$SMOKE_DISPLAY" xwd -id "$1" -silent -out "$WORK/h_$2.xwd" >> "$WORK/xwd.log" 2>&1
}
input_undo() {
  local w="$1"
  snap "$w" before
  stroke "$w" 200 250 10 3 25
  snap "$w" after
  XDO key --window "$w" ctrl+z
  snap "$w" undo
  XDO key --window "$w" ctrl+shift+z
  snap "$w" redo
  XDO key --window "$w" z
  snap "$w" plainz
}
if command -v xwd > /dev/null 2>&1; then
  HH="$(new_home home_h)"
  if [ -s "$DEFAULTS" ]; then
    mkdir -p "$HH/.config/minepaint"
    cp "$DEFAULTS" "$(conf_of "$HH")"
  fi
  run_app h "$HH" input_undo
  h_ok=1
  [ "$RUN_RC" -eq 0 ] || { h_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
  [ ! -s "$WORK/h.err" ] || { h_ok=0; note "stderr bos degil"; }
  for f in before after undo redo plainz; do
    [ -s "$WORK/h_$f.xwd" ] || { h_ok=0; note "goruntu yok: $f (xwd.log: $(head -c 200 "$WORK/xwd.log" 2> /dev/null))"; }
  done
  if [ "$h_ok" -eq 1 ]; then
    cmp -s "$WORK/h_before.xwd" "$WORK/h_after.xwd" && { h_ok=0; note "vurus ekrani degistirmedi (before == after)"; }
    cmp -s "$WORK/h_before.xwd" "$WORK/h_undo.xwd" || { h_ok=0; note "Ctrl+Z sonrasi goruntu vurus oncesinden farkli"; }
    cmp -s "$WORK/h_after.xwd" "$WORK/h_redo.xwd" || { h_ok=0; note "Ctrl+Shift+Z sonrasi goruntu vurus sonrasindan farkli"; }
    cmp -s "$WORK/h_redo.xwd" "$WORK/h_plainz.xwd" || { h_ok=0; note "Control'suz z goruntuyu degistirdi"; }
  fi
  sanitizer_clean h || h_ok=0
  if [ "$h_ok" -eq 1 ]; then
    ok "(h) geri al / yinele: Ctrl+Z goruntusu = vurus oncesi, Ctrl+Shift+Z = vurus sonrasi, vurus gorunur, Control'suz z islemsiz; rc=0, bos stderr"
  else
    bad "(h) geri al / yinele piksel denetimi"
    show_err h
  fi
else
  echo "atla (h) geri al piksel denetimi: PATH'te xwd yok (nix-shell -p xdotool xorg.xwd ...)"
fi

# ---------------------------------------------------------------------------------------------- (s)
# HiDPI olcegi. Pencere fiziksel 1000x600; q = 8'de dock fiziksel x 500..1000, icerigi mantiksal (x2).
input_s_red4() { click "$1" 943 65; sleep 0.2; }     # q = 4: kirmizi swatch (dock yerel 193, 65)
input_s_red8() { click "$1" 886 130; sleep 0.2; }    # q = 8: ayni mantiksal nokta (500 + 193 * 2, 65 * 2)
input_s_old8() { click "$1" 943 65; sleep 0.2; }     # q = 8: eski fiziksel nokta (mantiksal yerel 221, 32)
S_SNAP=""
input_s_snap() { sleep 0.5; DISPLAY="$SMOKE_DISPLAY" xwd -id "$1" -silent -out "$WORK/s_$S_SNAP.xwd" >> "$WORK/xwd.log" 2>&1; }
# Bos tuvalde satir Y'de soldan ilk (x = 0 pikselinden) farkli pikselin x'i; Y = 100, 300, 500 icin bosluklu liste.
dock_edge() {
  python3 - "$1" << 'PYEOF'
import struct, sys
d = open(sys.argv[1], "rb").read()
h = struct.unpack(">25I", d[:100])
hsize, w, hh, bpp, bpl, ncol = h[0], h[4], h[5], h[11], h[12], h[19]
off, px = hsize + 12 * ncol, bpp // 8
out = []
for y in (100, 300, 500):
    row = d[off + y * bpl: off + y * bpl + w * px]
    first = row[:px]
    out.append(str(next((x for x in range(w) if row[x * px:(x + 1) * px] != first), -1)))
print(" ".join(out))
PYEOF
}
s_run() { # s_run ETIKET DPI GIRDI -> $WORK/ETIKET.err, oturum: $(conf_of "$WORK/home_ETIKET")
  local h
  h="$(new_home "home_$1")"
  if [ -s "$DEFAULTS" ]; then mkdir -p "$h/.config/minepaint"; cp "$DEFAULTS" "$(conf_of "$h")"; fi
  load_xft_dpi "$2"
  run_app "$1" "$h" "$3"
  load_xft_dpi 96
  if [ "$RUN_RC" -ne 0 ] || ! sanitizer_clean "$1"; then S_BAD="$S_BAD $1:rc=$RUN_RC"; fi
}
S_BAD=""
s_ok=1
s_run s4 96 input_s_red4
s_run s8 192 input_s_red8
s_run s8old 192 input_s_old8
[ -z "$S_BAD" ] || { s_ok=0; note "rc/sanitizer:$S_BAD"; }
for t in s4 s8 s8old; do
  [ ! -s "$WORK/$t.err" ] || { s_ok=0; note "$t: stderr bos degil"; show_err "$t"; }
  [ -s "$(conf_of "$WORK/home_$t")" ] || { s_ok=0; note "$t: oturum yazilmadi"; }
done
cmp -s "$(conf_of "$WORK/home_s4")" "$(conf_of "$WORK/home_s8")" \
  || { s_ok=0; note "q = 8 tiklamasi (886, 130) q = 4'teki (943, 65) ile ayni oturumu yazmadi"; \
       diff "$(conf_of "$WORK/home_s4")" "$(conf_of "$WORK/home_s8")" | head -n 6 | sed 's/^/       /'; }
cmp -s "$(conf_of "$WORK/home_s4")" "$(conf_of "$WORK/home_s8old")" \
  && { s_ok=0; note "q = 8'de eski fiziksel nokta (943, 65) da ayni oturumu yazdi (olcek uygulanmamis)"; }
[ -s "$DEFAULTS" ] && cmp -s "$DEFAULTS" "$(conf_of "$WORK/home_s4")" \
  && { s_ok=0; note "swatch tiklamasi oturumu degistirmedi (denetim anlamsiz)"; }
if [ "$s_ok" -eq 1 ]; then
  ok "(s1) HiDPI q = 8: (886, 130) tiklamasi q = 4'teki (943, 65) ile ayni oturumu yazdi, eski nokta farkli; bos stderr"
else
  bad "(s1) HiDPI girdi donusumu"
fi
if command -v xwd > /dev/null 2>&1; then
  S_BAD=""
  S_SNAP=q4; s_run s4x 96 input_s_snap
  S_SNAP=q8; s_run s8x 192 input_s_snap
  e4="$(dock_edge "$WORK/s_q4.xwd" 2>&1)"
  e8="$(dock_edge "$WORK/s_q8.xwd" 2>&1)"
  if [ "$e4" = "750 750 750" ] && [ "$e8" = "500 500 500" ] && [ ! -s "$WORK/s4x.err" ] && [ ! -s "$WORK/s8x.err" ] \
     && [ -z "$S_BAD" ]; then
    ok "(s2) HiDPI dock fiziksel genisligi: soldan ilk dock pikseli q = 4'te x = 750, q = 8'de x = 500 (500 fiziksel piksel)"
  else
    bad "(s2) HiDPI dock genisligi: q = 4 kenar [$e4] (beklenen 750 x3), q = 8 kenar [$e8] (beklenen 500 x3)$S_BAD"
  fi
else
  echo "atla (s2) HiDPI dock genisligi piksel denetimi: PATH'te xwd yok (nix-shell -p xdotool xorg.xwd ...)"
fi

# ---------------------------------------------------------------------------------------------- (s3)
# Ayarlar penceresi HiDPI: mantiksal pencere 600x360 (q = 8'de fiziksel 1200x720, Xvfb ekrani 1280x800 icinde), panel
# kokeni ((600 - 560) / 2, (360 - 300) / 2) = (20, 30). Mantiksal noktalar (layout.dats set_irect): ayar dugmesi
# merkezi (dock sag: 350 + 178 + 14, 22) = (542, 22); SOL (dock konumu hucre 0) merkezi (20 + 366 + 40, 30 + 64 + 12)
# = (426, 106); ARKA PLAN (kategori hucre 1) merkezi (20 + 16 + 70, 30 + 84 + 12) = (106, 126); renk alani
# (20 + 184 + 120, 30 + 118 + 45) = (324, 193). S3_F fiziksel carpan.
S3_F=1
S3_Q=""
s3_click() { click "$1" $(($2 * S3_F)) $(($3 * S3_F)); sleep 0.3; }
s3_snap() {
  command -v xwd > /dev/null 2>&1 || return 0
  sleep 0.5
  DISPLAY="$SMOKE_DISPLAY" xwd -id "$1" -silent -out "$WORK/s3_${S3_Q}_$2.xwd" >> "$WORK/xwd.log" 2>&1
}
input_s3() {
  local w="$1"
  XDO windowsize "$w" $((600 * S3_F)) $((360 * S3_F))
  sleep 0.5
  s3_click "$w" 542 22    # ayar dugmesi
  s3_click "$w" 426 106   # SOL
  s3_snap "$w" page0
  s3_click "$w" 106 126   # ARKA PLAN
  s3_snap "$w" page1
  s3_click "$w" 324 193   # renk alani (doygunluk 0.5, deger 0.5)
  XDO key --window "$w" Escape   # ayarlari kapat (ikinci Escape uygulamayi kapatir: run_app)
  sleep 0.2
}
input_s3_4() { S3_F=1; S3_Q=q4; input_s3 "$1"; }
input_s3_8() { S3_F=2; S3_Q=q8; input_s3 "$1"; }
input_s3_8log() { S3_F=1; S3_Q=q8log; input_s3 "$1"; }
S_BAD=""
s3_ok=1
s_run s3q4 96 input_s3_4
s_run s3q8 192 input_s3_8
s_run s3q8log 192 input_s3_8log
[ -z "$S_BAD" ] || { s3_ok=0; note "rc/sanitizer:$S_BAD"; }
for t in s3q4 s3q8 s3q8log; do
  [ ! -s "$WORK/$t.err" ] || { s3_ok=0; note "$t: stderr bos degil"; show_err "$t"; }
  [ -s "$(conf_of "$WORK/home_$t")" ] || { s3_ok=0; note "$t: oturum yazilmadi"; }
done
S3_4="$(conf_of "$WORK/home_s3q4")"
cmp -s "$S3_4" "$(conf_of "$WORK/home_s3q8")" \
  || { s3_ok=0; note "q = 8 ayar tiklamalari (x2) q = 4'teki ile ayni oturumu yazmadi"; \
       diff "$S3_4" "$(conf_of "$WORK/home_s3q8")" | head -n 6 | sed 's/^/       /'; }
cmp -s "$S3_4" "$(conf_of "$WORK/home_s3q8log")" \
  && { s3_ok=0; note "q = 8'de x2'siz (mantiksal) noktalar da ayni oturumu yazdi (olcek uygulanmamis)"; }
if [ -s "$DEFAULTS" ]; then
  grep -q '^dock ' "$DEFAULTS" && [ "$(grep '^dock ' "$DEFAULTS")" != "$(grep '^dock ' "$S3_4")" ] \
    || { s3_ok=0; note "SOL tiklamasi dock satirini degistirmedi: [$(grep '^dock ' "$DEFAULTS")] -> [$(grep '^dock ' "$S3_4")]"; }
  grep -q '^bg ' "$DEFAULTS" && [ "$(grep '^bg ' "$DEFAULTS")" != "$(grep '^bg ' "$S3_4")" ] \
    || { s3_ok=0; note "ARKA PLAN sayfasindaki renk alani tiklamasi bg satirini degistirmedi (sayfa acilmadi)"; }
else
  s3_ok=0; note "varsayilan oturum yok (denetim anlamsiz)"
fi
s3_shots=""
if command -v xwd > /dev/null 2>&1; then
  for q in q4 q8; do
    if [ -s "$WORK/s3_${q}_page0.xwd" ] && [ -s "$WORK/s3_${q}_page1.xwd" ]; then
      cmp -s "$WORK/s3_${q}_page0.xwd" "$WORK/s3_${q}_page1.xwd" && { s3_ok=0; note "$q: iki sayfanin goruntusu ayni"; }
    else
      s3_ok=0; note "$q: sayfa goruntusu yok"
    fi
  done
  s3_shots=", iki sayfanin goruntusu farkli"
fi
if [ "$s3_ok" -eq 1 ]; then
  ok "(s3) HiDPI ayarlar penceresi: q = 8'de x2 tiklamalar (ayar, SOL, ARKA PLAN, renk alani) q = 4 ile ayni oturumu yazdi (dock sol, arkaplan degisti), x2'siz farkli$s3_shots; bos stderr"
else
  bad "(s3) HiDPI ayarlar penceresi"
fi

# ---------------------------------------------------------------------------------------------- (k)
# Dock onbellegi: her degisiklikten sonra X1 (k_<n>a) ve boyut gidis-donusu sonrasi X2 (k_<n>b).
K_N=0
K_TAG=""
k_snap() { sleep 0.6; DISPLAY="$SMOKE_DISPLAY" xwd -id "$1" -silent -out "$WORK/${K_TAG}_$2.xwd" >> "$WORK/xwd.log" 2>&1; }
k_step() { # k_step W ADIM_ADI: X1, gidis-donus, X2
  K_N=$((K_N + 1))
  k_snap "$1" "${K_N}a"
  XDO windowsize "$1" 1001 901
  sleep 0.3
  XDO windowsize "$1" 1000 900
  k_snap "$1" "${K_N}b"
  echo "$K_N $2" >> "$WORK/${K_TAG}_steps"
}
k_begin() { XDO windowsize "$1" 1000 900; sleep 0.5; K_N=0; : > "$WORK/${K_TAG}_steps"; k_snap "$1" 0b; }
input_k4() {
  local w="$1"
  k_begin "$w"
  XDO mousemove --window "$w" 860 286; XDO mousedown 1; XDO mousemove --window "$w" 930 286; XDO mouseup 1
  k_step "$w" "kaydirici surukleme"
  click "$w" 870 123; k_step "$w" "ton cubugu"
  click "$w" 830 238; k_step "$w" "hex alani duzenleme"
  XDO key --window "$w" 1 2 3; k_step "$w" "hex yazma"
  XDO key --window "$w" Return; k_step "$w" "hex Enter"
  click "$w" 900 580; k_step "$w" "grup sekmesi"
  XDO mousemove --window "$w" 870 750; XDO click 5; XDO click 5; k_step "$w" "firca listesi kaydirma"
  click "$w" 942 22; k_step "$w" "ayarlar acik"
  click "$w" 625 376; k_step "$w" "dock sola"
  click "$w" 723 322; k_step "$w" "ayarlar kapali"
}
input_k8() {
  local w="$1"
  k_begin "$w"
  XDO mousemove --window "$w" 600 572; XDO mousedown 1; XDO mousemove --window "$w" 700 572; XDO mouseup 1
  k_step "$w" "q = 8 kaydirici surukleme"
  click "$w" 884 44; k_step "$w" "q = 8 ayarlar acik"
  XDO key --window "$w" Escape; k_step "$w" "q = 8 ayarlar kapali (Esc)"
}
k_check() { # k_check ETIKET -> 0 iyi
  local t="$1" n name rc=0 prev
  while read -r n name; do
    prev=$((n - 1))
    if [ ! -s "$WORK/${t}_${n}a.xwd" ] || [ ! -s "$WORK/${t}_${n}b.xwd" ]; then
      note "$t adim $n ($name): goruntu yok"; rc=1; continue
    fi
    cmp -s "$WORK/${t}_${prev}b.xwd" "$WORK/${t}_${n}a.xwd" && { note "$t adim $n ($name): degisiklik gorunmedi"; rc=1; }
    cmp -s "$WORK/${t}_${n}a.xwd" "$WORK/${t}_${n}b.xwd" \
      || { note "$t adim $n ($name): goruntu yeniden kurulumdan sonra farkli (onbellek bayat)"; rc=1; }
  done < "$WORK/${t}_steps"
  return "$rc"
}
if command -v xwd > /dev/null 2>&1; then
  S_BAD=""
  K_TAG=k4; s_run k4 96 input_k4
  K_TAG=k8; s_run k8 192 input_k8
  k_ok=1
  [ -z "$S_BAD" ] || { k_ok=0; note "rc/sanitizer:$S_BAD"; }
  for t in k4 k8; do
    [ ! -s "$WORK/$t.err" ] || { k_ok=0; note "$t: stderr bos degil"; show_err "$t"; }
    k_check "$t" || k_ok=0
  done
  if [ "$k_ok" -eq 1 ]; then
    ok "(k) dock onbellegi: $(cat "$WORK/k4_steps" "$WORK/k8_steps" | wc -l) degisiklik (q = 4 ve q = 8) gorunur ve boyut gidis-donusu sonrasi goruntuyle bayt bayt ayni; rc=0, bos stderr"
  else
    bad "(k) dock onbellegi piksel denetimi"
  fi
else
  echo "atla (k) dock onbellegi piksel denetimi: PATH'te xwd yok (nix-shell -p xdotool xorg.xwd ...)"
fi

echo "app_smoke: total=$total fail=$fail"
[ "$fail" -eq 0 ]
