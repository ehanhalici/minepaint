#!/usr/bin/env bash
# Uctan uca duman kapisi: GERCEK minepaint ikilisi Xvfb uzerinde, xdotool ile sentetik girdiyle kosulur.
#
# Kullanim:
#   scripts/app_smoke.sh [--ubsan] <ikili>
#   Ornek (xdotool yalniz nixpkgs'ten gelir; Xvfb /run/current-system/sw/bin'dedir):
#     nix-shell -p xdotool --run "nix-shell --run 'bash scripts/app_smoke.sh build-verify/minepaint'"
#   UBSan derlemesiyle (her `runtime error:` satiri kosuyu dusurur; bu kip yalniz UBSAN_OPTIONS ekler, denetim her
#   kipte acik):
#     nix-shell --run 'cmake -S . -B build-ubsan -DMINEPAINT_UBSAN=ON && cmake --build build-ubsan -j'
#     nix-shell -p xdotool --run "nix-shell --run 'bash scripts/app_smoke.sh --ubsan build-ubsan/minepaint'"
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
#  (d) yazilamaz yapilandirma dizini: kayit hatasi (`open_tmp_failed`) tam bir kez loglanir, rc=0, onceki dosya
#      degismedi, `.tmp` kalmadi (root ise atlanir: izinler etkisiz)
#  (e) MINEPAINT_MEMCHECK=1: `mem_live` satiri tam bir kez yazilir ve hem girdisiz hem yogun girdili kosuda temiz
#      cikista canli ATS blogu TAM 0'dir (`"blocks":0,"bytes":0`): surec omurlu tablo yoktur, her sahip (canvas/firca/
#      katman/egri/rng/vurus arenalari, arayuz, girdi ve XI2 durumu) normal kapanista serbest birakilir (G25). Ekransiz
#      acilisin erken cikisi (f2) da 0 blokla raporlanir. Izinli kalinti kumesi (MEM_RESIDUAL) bostur.
#  (f) ekran yok (DISPLAY tanimsiz): yapilandirilmis basarisizlik satiri (JSON `"event":` ya da `event=`, ekran
#      adini anar) ve rc=1; (f2) ayni erken cikis MINEPAINT_MEMCHECK=1 ile: canli blok tam 0
#  (g) MINEPAINT_MEMCHECK=3 + kabugun olay yollari (vurus, pan, tekerlek, bosluk, kenar cubugu ac/kapa, yeniden
#      boyutlandirma; input_loop_shell): oturum yuklemesinden once (load_start), olay dongusunden once (loop_start)
#      ve sonra (loop_end) ve oturum kaydindan sonra (save_end) yazilan `mem_allocs` satirlari (basarili ATS tahsis
#      cagrisi sayaci) tam birer kez ve DORDU ESIT: baslangic kurulumundan (olay/oturum tamponlari, dunya kutusu)
#      sonra yukleme, dongu (ilk kare dahil) ve kayit hicbir ATS tahsisi yapmaz (yalniz bozma serbest birakir); oturum
#      dosyasi gercekten yuklenir ve yazilir; canli blok yine tam 0. Kenar cubugu icerigi dahil (swatch, ton, renk alani,
#      kaydirici, sifirla, grup sekmeleri ve firca LISTESI: katalog yuklemesi yigin tablolariyla, tahsissiz)
set -u

UBSAN=0
if [ "${1:-}" = "--ubsan" ]; then UBSAN=1; shift; fi
BIN="${1:-}"
if [ -z "$BIN" ]; then
  echo "kullanim: scripts/app_smoke.sh [--ubsan] <ikili>" >&2
  exit 2
fi
if [ ! -x "$BIN" ]; then
  echo "app_smoke: HATA: ikili yok ya da calistirilamaz: $BIN" >&2
  exit 2
fi
BIN="$(cd "$(dirname "$BIN")" && pwd)/$(basename "$BIN")"

missing=""
command -v Xvfb > /dev/null 2>&1 || missing="$missing Xvfb"
command -v xdotool > /dev/null 2>&1 || missing="$missing xdotool"
if [ -n "$missing" ]; then
  echo "app_smoke: ATLANDI: PATH'te yok:$missing"
  echo "  calistirmak icin: nix-shell -p xdotool --run \"nix-shell --run 'bash scripts/app_smoke.sh $BIN'\""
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

# --- Xvfb: :0 asla; kilit dosyasi olmayan ilk ekran ---
start_xvfb() {
  local n
  for n in $(seq 90 189); do
    if [ -e "/tmp/.X$n-lock" ] || [ -e "/tmp/.X11-unix/X$n" ]; then continue; fi
    Xvfb ":$n" -screen 0 1280x800x24 -nolisten tcp > "$WORK/xvfb.log" 2>&1 &
    XVFB_PID=$!
    local i
    for i in $(seq 50); do
      if ! kill -0 "$XVFB_PID" 2> /dev/null; then break; fi
      if DISPLAY=":$n" xdotool getdisplaygeometry > /dev/null 2>&1; then
        SMOKE_DISPLAY=":$n"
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
  if [ "$UBSAN" -eq 1 ]; then extra+=("UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1"); fi
  env -u MINEPAINT_MEMCHECK -u MINEPAINT_ALLOC_FAIL_AT DISPLAY="$SMOKE_DISPLAY" HOME="$home" "${extra[@]}" \
    "$BIN" > "$WORK/$tag.out" 2> "$WORK/$tag.err" &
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
mem_blocks() { # mem_live satiri tam bir kez olmali; "blocks bytes" yazar
  local n
  n="$(grep -c '"event":"mem_live"' "$WORK/$1.err")"
  [ "$n" -eq 1 ] || { echo "x"; return; }
  sed -n 's/.*"event":"mem_live","blocks":\([0-9][0-9]*\),"bytes":\([0-9][0-9]*\).*/\1 \2/p' "$WORK/$1.err"
}
# Temiz cikista izinli canli blok kalintisi: BOS (tam 0 blok, 0 bayt).
MEM_RESIDUAL="0 0"
HE1="$(new_home home_e1)"
HE2="$(new_home home_e2)"
if [ -s "$DEFAULTS" ]; then
  mkdir -p "$HE1/.config/minepaint" "$HE2/.config/minepaint"
  cp "$DEFAULTS" "$(conf_of "$HE1")"
  cp "$DEFAULTS" "$(conf_of "$HE2")"
fi
run_app e_idle "$HE1" input_none MINEPAINT_MEMCHECK=1
rc1=$RUN_RC
run_app e_heavy "$HE2" input_heavy MINEPAINT_MEMCHECK=1
rc2=$RUN_RC
b1="$(mem_blocks e_idle)"
b2="$(mem_blocks e_heavy)"
if [ "$rc1" -eq 0 ] && [ "$rc2" -eq 0 ] && [ "$b1" = "$MEM_RESIDUAL" ] && [ "$b2" = "$MEM_RESIDUAL" ] \
   && sanitizer_clean e_idle && sanitizer_clean e_heavy; then
  ok "(e) MINEPAINT_MEMCHECK=1: temiz cikista canli blok/bayt girdisiz=[$b1], yogun girdi=[$b2] (beklenen tam [$MEM_RESIDUAL])"
else
  bad "(e) MINEPAINT_MEMCHECK=1: rc=$rc1/$rc2, canli blok/bayt girdisiz=[${b1:-?}] yogun=[${b2:-?}] (beklenen tam [$MEM_RESIDUAL], satir tam bir kez)"
  show_err e_idle
  show_err e_heavy
fi

# ---------------------------------------------------------------------------------------------- (f)
HF="$(new_home home_f)"
env -u DISPLAY -u WAYLAND_DISPLAY -u MINEPAINT_MEMCHECK HOME="$HF" "$BIN" > "$WORK/f.out" 2> "$WORK/f.err" &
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
sanitizer_clean f || f_ok=0
if [ "$f_ok" -eq 1 ]; then
  ok "(f) ekran yok: yapilandirilmis basarisizlik, rc=1"
else
  bad "(f) ekran yok"
  show_err f
fi

# (f2) ekran yok + MINEPAINT_MEMCHECK=1: erken (rc=1) cikis yolunda da sahipler birakilir, kalinti tam bos.
HF2="$(new_home home_f2)"
env -u DISPLAY -u WAYLAND_DISPLAY HOME="$HF2" MINEPAINT_MEMCHECK=1 "$BIN" > "$WORK/f2.out" 2> "$WORK/f2.err" &
APP_PID=$!
for _ in $(seq 100); do kill -0 "$APP_PID" 2> /dev/null || break; sleep 0.1; done
if kill -0 "$APP_PID" 2> /dev/null; then kill -9 "$APP_PID" 2> /dev/null; fi
wait "$APP_PID"
rcf2=$?
APP_PID=""
bf2="$(mem_blocks f2)"
if [ "$rcf2" -eq 1 ] && [ "$bf2" = "$MEM_RESIDUAL" ] && sanitizer_clean f2; then
  ok "(f2) ekran yok + MINEPAINT_MEMCHECK=1: rc=1, canli blok/bayt [$bf2] (beklenen tam [$MEM_RESIDUAL])"
else
  bad "(f2) ekran yok + MINEPAINT_MEMCHECK=1: rc=$rcf2, canli blok/bayt [${bf2:-?}] (beklenen rc=1 ve [$MEM_RESIDUAL])"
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
alloc_calls() { # mem_allocs PHASE satiri tam bir kez olmali; sayiyi yazar
  local n
  n="$(grep -c "\"event\":\"mem_allocs\",\"phase\":\"$2\"" "$WORK/$1.err")"
  [ "$n" -eq 1 ] || { echo "x"; return; }
  sed -n "s/.*\"event\":\"mem_allocs\",\"phase\":\"$2\",\"calls\":\([0-9][0-9]*\)}.*/\1/p" "$WORK/$1.err"
}
HG="$(new_home home_g)"
if [ -s "$DEFAULTS" ]; then
  mkdir -p "$HG/.config/minepaint"
  cp "$DEFAULTS" "$(conf_of "$HG")"
fi
run_app g "$HG" input_loop_shell MINEPAINT_MEMCHECK=3
al="$(alloc_calls g load_start)"
a0="$(alloc_calls g loop_start)"
a1="$(alloc_calls g loop_end)"
as="$(alloc_calls g save_end)"
bg="$(mem_blocks g)"
nextra="$(grep -v -c '"event":"mem_allocs"\|"event":"mem_live"' "$WORK/g.err")"
saved=0
[ -s "$(conf_of "$HG")" ] && grep -q '^color ' "$(conf_of "$HG")" && [ ! -e "$(conf_of "$HG").tmp" ] && saved=1
if [ "$RUN_RC" -eq 0 ] && [ "$al" != "x" ] && [ -n "$al" ] && [ "$al" = "$a0" ] && [ "$a0" = "$a1" ] \
   && [ "$a1" = "$as" ] && [ "$bg" = "$MEM_RESIDUAL" ] && [ "$nextra" -eq 0 ] && [ "$saved" -eq 1 ] \
   && sanitizer_clean g; then
  ok "(g) MINEPAINT_MEMCHECK=3 oturum yukleme + kabuk olay yollari + yeniden boyutlandirma + oturum kaydi: tahsis cagrisi yukleme oncesi/dongu basi/dongu sonu/kayit sonrasi $al/$a0/$a1/$as (esit: baslangic kurulumundan sonra tahsis yok), oturum yazildi, canli blok [$bg]"
else
  bad "(g) MINEPAINT_MEMCHECK=3: rc=$RUN_RC, tahsis cagrisi load_start=[${al:-?}] loop_start=[${a0:-?}] loop_end=[${a1:-?}] save_end=[${as:-?}] (esit olmali), oturum yazildi=$saved, canli blok [${bg:-?}], baska satir $nextra"
  show_err g
fi

echo "app_smoke: total=$total fail=$fail"
[ "$fail" -eq 0 ]
