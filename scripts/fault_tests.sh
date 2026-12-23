#!/usr/bin/env bash
# Oturum kaydi/yuklemesi G/C hata yollari: GERCEK minepaint ikilisi Xvfb uzerinde, LD_PRELOAD hata enjeksiyonuyla
# (tests/fault/fault_shim.c; kaynak degisikligi yok) kosulur. window/effects.dats `perform` yorumlayicisinin her
# basarisizlik dali tetiklenir ve sonucu denetlenir.
#
# Kullanim:
#   nix-shell -p xdotool --run "nix-shell --run 'bash scripts/fault_tests.sh build-verify/minepaint'"
# Xvfb, xdotool ya da clang PATH'te yoksa ATLANIR (acik mesaj, cikis 0). Gercek HOME'a ve :0'a HIC dokunulmaz: her
# kosu kendi gecici HOME'unu kullanir, Xvfb :90..:189 arasindaki bos bir ekranda baslatilir ve cikista kapatilir.
# FAULT_TESTS_KEEP=1 calisma dizinini birakir.
#
# Kayit senaryolari (onceki iyi dosya P = varsayilanlar + `color 0.1 0.2 0.3`; kayit basarili olsaydi renk satiri
# `%.9g` bicimine cevrilir ve kenar cubugu tiklamasi rengi degistirirdi, yani P'nin bayt bayt korunmasi anlamlidir):
#  (k0) kontrol: shim yuklu, enjeksiyon yok -> rc=0, bos stderr, dosya degisti, .tmp yok (shim saydam; Mesa/X etkilenmez)
#  (k1) fputs 1. satir / (k2) fputs 5. satir -> write_failed
#  (k3) fflush -> sync_failed            (k4) fsync -> sync_failed
#  (k5) gecici dosyanin fclose'u (yazim basarili) -> write_failed, rename yok
#  (k6) rename -> rename_failed
#  (k7) mkdir ~/.config/minepaint (dizin yok) -> open_tmp_failed; (k8) mkdir hatasi dizin varken zararsiz
#  (k9) fsync + unlink (gecici dosya silinemez) -> sync_failed; tek artik session.conf.tmp (loglanmaz, belgelenir)
#  Her (k1..k7, k9) icin: reason/fallback TAM BIR KEZ, stderr'de baska satir yok, rc=0, P bayt bayt ayni,
#  .tmp yok (k9 haric), enjeksiyon gercekten oturum dosyasinda ve tam bir kez oldu (shim gunlugu); ardindan
#  shim'siz normal kosu P'yi temiz yukler (rc=0, bos stderr, cikis dosyasi = P'nin `%.9g` bicimi, .tmp yok).
#  fwrite: uygulama oturum yolunda fwrite kullanmaz (k0 gunlugunde 0 cagri; senaryo yok).
# Okuma senaryolari (onceki dosya R = yogun girdili kosunun kaydi, varsayilandan farkli):
#  (o0) kontrol: shim yuklu, girdisiz kosu -> dosya bayt bayt ayni
#  RF = R'nin renk satiri `color 0.1 0.2 0.3` (kayit olsaydi `%.9g` bicimine cevrilirdi: RFC).
#  (o1) fgets 15. satirda / (o2) ilk satirda okuma hatasi (NULL + ferror): session_load failed read_failed tam bir
#       kez, hicbir satir uygulanmaz, cikistaki kayit bastirilir (session_save rejected load_failed_earlier tam bir
#       kez; fputs/rename cagrisi yok), RF bayt bayt ayni; ardindan shim'siz kosu RF'yi temiz yukler (cikis RFC).
#  (o3) tam 4096 satir (tavan): kesilme yok, kayit yapilir. (o4) 4097 satir: too_many_lines/ignore_rest ve
#       load_truncated_earlier/keep_previous_file tam birer kez, dosya bayt bayt ayni (okunmayan kisim korunur).
#  (o5) okuma akisinin fclose'u EIO: yukleme gecerli (sonuc kapanistan once kesin), log yok, kayit yapilir (RFC).
# X/GLX/saat senaryolari (tests/fault/x_shim.c: yalniz uygulama ikilisinin kendi cagrilari; malloc araya alinmaz):
#  (x1..x21) bilgi tasimayan Xlib donusleri (XMapWindow, XStoreName, XSetWMProtocols, XFree: gorsel ve XI2 etiket
#       atomu, XDefineCursor, XFreeCursor, XDestroyWindow, XCloseDisplay, XNextEvent, XPeekEvent), XPending -1, GLX
#       baglam birakma False, GLX gorsel/baglam/etkinlestirme basarisizligi (rc=1), XInput2 kurulumu (uzanti yok, surum
#       < 2.0, XISelectEvents), clock_gettime -1, nanosleep EINTR: her biri beklenen satiri TAM bir kez yazar, stderr'de
#       baska satir yok, rc beklenen (0 ya da kurulum hatasinda 1), enjeksiyon gercekten uygulama cagrisinda oldu.
#  (e1..e7) XNextEvent'in dondurdugu olayin dis veri alanlari (window/events.dats decode_*): konum, pencere boyutu, X
#       zamani (ButtonPress ve MotionNotify), buton numarasi, ClientMessage atomu (2^32 ve -1) aralik disinda ->
#       x_event/coord_out_of_range TAM bir kez; (e0) her alan aralik ust/alt sinirinda -> bos stderr.
#  (r1..r4) HiDPI olcegi (XResourceManagerString enjeksiyonu): NULL (kaynak yok), Xft.dpi satiri olmayan dizge ->
#       ui_scale/xft_dpi_missing; `Xft.dpi: 960` ve `Xft.dpi: 20` -> ui_scale/xft_dpi_out_of_range TAM bir kez (q = 4 ile
#       surer); (r0) `Xft.dpi: 192` (q = 8) kabul: bos stderr, rc=0. Taban cizgisi: ozel ekranda `Xft.dpi: 96` (xrdb).
#  (d1) dab_limit kabuk katmani (window/events.dats report_frame_rejects): yakinlastirilmis tuvalde kucuk fircayla
#       vurus ortasinda iki olay x = -65535 / 65535 -> dab_limit/max_dabs_per_motion en az bir kez, baska satir yok.
set -u

BIN="${1:-}"
if [ -z "$BIN" ]; then
  echo "kullanim: scripts/fault_tests.sh <ikili>" >&2
  exit 2
fi
if [ ! -x "$BIN" ]; then
  echo "fault_tests: HATA: ikili yok ya da calistirilamaz: $BIN" >&2
  exit 2
fi
BIN="$(cd "$(dirname "$BIN")" && pwd)/$(basename "$BIN")"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

missing=""
command -v Xvfb > /dev/null 2>&1 || missing="$missing Xvfb"
command -v xdotool > /dev/null 2>&1 || missing="$missing xdotool"
command -v clang > /dev/null 2>&1 || missing="$missing clang"
command -v xrdb > /dev/null 2>&1 || missing="$missing xrdb"
if [ -n "$missing" ]; then
  echo "fault_tests: ATLANDI: PATH'te yok:$missing"
  echo "  calistirmak icin: nix-shell -p xdotool --run \"nix-shell --run 'bash scripts/fault_tests.sh $BIN'\""
  exit 0
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-fault.XXXXXX")"
XVFB_PID=""
APP_PID=""
cleanup() {
  if [ -n "$APP_PID" ]; then kill -9 "$APP_PID" 2> /dev/null; fi
  if [ -n "$XVFB_PID" ]; then kill "$XVFB_PID" 2> /dev/null; wait "$XVFB_PID" 2> /dev/null; fi
  chmod -R u+w "$WORK" 2> /dev/null
  if [ "${FAULT_TESTS_KEEP:-0}" = "1" ]; then echo "fault_tests: calisma dizini korundu: $WORK"; else rm -rf "$WORK"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

SHIM="$WORK/fault_shim.so"
if ! clang -shared -fPIC -O1 -Wall -Wextra -Werror -o "$SHIM" "$ROOT/tests/fault/fault_shim.c" -ldl -lpthread \
     > "$WORK/shim.log" 2>&1; then
  echo "fault_tests: HATA: shim derlenemedi"; head -n 20 "$WORK/shim.log"; exit 1
fi

XSHIM="$WORK/x_shim.so"
if ! clang -shared -fPIC -O1 -Wall -Wextra -Werror -o "$XSHIM" "$ROOT/tests/fault/x_shim.c" -ldl -lpthread \
     > "$WORK/xshim.log" 2>&1; then
  echo "fault_tests: HATA: x_shim derlenemedi"; head -n 20 "$WORK/xshim.log"; exit 1
fi

total=0
fail=0
ok() { total=$((total + 1)); echo "ok   $1"; }
bad() { total=$((total + 1)); fail=$((fail + 1)); echo "FAIL $1"; }
note() { echo "     $1"; }

# HiDPI taban cizgisi: ozel ekranin kok RESOURCE_MANAGER ozelligine `Xft.dpi: 96` yuklenir (q = 4, birim olcek). Xvfb'de
# bu ozellik yoktur; olmasa her kosu acilista ui_scale/xft_dpi_missing yazardi (bos stderr iddialari). Ret yollari
# tests/fault/x_shim.c XResourceManagerString enjeksiyonuyla ayri senaryolardir.
# Xvfb `-noreset` ile baslar: son istemci ayrilinca sunucu sifirlanip kok ozelliklerini (RESOURCE_MANAGER dahil)
# silmesin (olculdu: -noreset olmadan xrdb'nin yukledigi ozellik xrdb cikinca kaybolur).
load_xft_dpi() { printf 'Xft.dpi:\t%s\n' "$2" | DISPLAY="$1" xrdb -nocpp -load - 2>> "$WORK/xrdb.log"; }
start_xvfb() {
  local n i
  for n in $(seq 90 189); do
    if [ -e "/tmp/.X$n-lock" ] || [ -e "/tmp/.X11-unix/X$n" ]; then continue; fi
    Xvfb ":$n" -screen 0 1280x800x24 -nolisten tcp -noreset > "$WORK/xvfb.log" 2>&1 &
    XVFB_PID=$!
    for i in $(seq 50); do
      if ! kill -0 "$XVFB_PID" 2> /dev/null; then break; fi
      if DISPLAY=":$n" xdotool getdisplaygeometry > /dev/null 2>&1; then
        FT_DISPLAY=":$n"
        load_xft_dpi "$FT_DISPLAY" 96 || return 1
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

FT_DISPLAY=""
if ! start_xvfb; then
  echo "fault_tests: HATA: Xvfb baslatilamadi (:90..:189)"; head -n 5 "$WORK/xvfb.log" 2> /dev/null
  exit 1
fi
echo "fault_tests: ikili=$BIN ekran=$FT_DISPLAY calisma=$WORK"

XDO() { DISPLAY="$FT_DISPLAY" xdotool "$@" >> "$WORK/xdotool.log" 2>&1; }
click() { XDO mousemove --window "$1" "$2" "$3"; XDO click 1; }
stroke() {
  local w="$1" x="$2" y="$3" dx="$4" dy="$5" k="$6" i
  XDO mousemove --window "$w" "$x" "$y"
  XDO mousedown 1
  for i in $(seq "$k"); do XDO mousemove --window "$w" $((x + i * dx)) $((y + i * dy)); done
  XDO mouseup 1
}
input_none() { sleep 0.5; }
# Kirmizi swatch (bugunku yerlesim: app_smoke.sh ile ayni koordinat): rengi ve active_swatch'i degistirir.
input_click() { click "$1" 943 65; sleep 0.2; }
input_rich() {
  local w="$1"
  stroke "$w" 120 150 12 4 15
  click "$w" 943 65
  click "$w" 897 527
  click "$w" 900 286
  click "$w" 900 330
  sleep 0.2
}

# run_app ETIKET HOME GIRDI [ORTAM...] -> $WORK/ETIKET.err, RUN_RC (app_smoke.sh ile ayni kalip)
RUN_RC=0
run_app() {
  local tag="$1" home="$2" input="$3"
  shift 3
  env -u MP_FAULT -u LD_PRELOAD \
    DISPLAY="$FT_DISPLAY" HOME="$home" "$@" "$BIN" > "$WORK/$tag.out" 2> "$WORK/$tag.err" &
  APP_PID=$!
  local w="" i
  for i in $(seq 100); do
    w="$(DISPLAY="$FT_DISPLAY" xdotool search --name '^MinePaint$' 2> /dev/null | head -n 1)"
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
    echo "fault_tests: $tag: 15 s icinde cikmadi (oldurdu)" >> "$WORK/$tag.err"
  else
    wait "$APP_PID"
    RUN_RC=$?
  fi
  APP_PID=""
  if [ -z "$w" ] && [ "$RUN_RC" -eq 0 ]; then
    RUN_RC=125
    echo "fault_tests: $tag: pencere bulunamadi" >> "$WORK/$tag.err"
  fi
}

show_err() { head -n 8 "$WORK/$1.err" | sed 's/^/       stderr: /'; }
token_count() { grep -Ec -- "(^|[^a-z_])$2=$3([^a-z0-9_]|\$)|\"$2\":\"$3\"" "$WORK/$1.err"; }
conf_of() { echo "$1/.config/minepaint/session.conf"; }
new_home() { mkdir -p "$WORK/$1" && echo "$WORK/$1"; }
# Shim gunlugunde op'un oturum dosyasi uzerindeki enjeksiyon / cagri sayisi.
injects() { grep -c "^inject $2 " "$WORK/$1.flog" 2> /dev/null || true; }
calls() { grep -c "^call $2 " "$WORK/$1.flog" 2> /dev/null || true; }
sanitizer_clean() { ! grep -Eq "runtime error:|AddressSanitizer|LeakSanitizer" "$WORK/$1.err"; }

# --- Hazirlik: varsayilan oturum (D), onceki iyi dosya (P) ve onun yeniden yukleme bicimi (PC) ---
HD="$(new_home home_defaults)"
run_app defaults "$HD" input_none
if [ "$RUN_RC" -ne 0 ] || [ ! -s "$(conf_of "$HD")" ] || [ -s "$WORK/defaults.err" ] \
   || ! grep -q '^color ' "$(conf_of "$HD")"; then
  echo "fault_tests: HATA: varsayilan oturum uretilemedi (rc=$RUN_RC)"; show_err defaults; exit 1
fi
D="$WORK/D.conf"; P="$WORK/P.conf"; PC="$WORK/PC.conf"
cp "$(conf_of "$HD")" "$D"
sed 's/^color .*/color 0.1 0.2 0.3/' "$D" > "$P"
sed 's/^color .*/color 0.100000001 0.200000003 0.300000012/' "$D" > "$PC"
NLINES="$(wc -l < "$D")"

prep_home() { # prep_home ETIKET -> HOME, icinde P
  local h
  h="$(new_home "home_$1")"
  mkdir -p "$h/.config/minepaint"
  cp "$P" "$(conf_of "$h")"
  echo "$h"
}

# Shim'siz normal kosu: P temiz yuklenir, cikista P'nin `%.9g` bicimi yazilir, .tmp kalmaz.
reload_ok() { # reload_ok ETIKET HOME
  local tag="$1_reload" h="$2"
  run_app "$tag" "$h" input_none
  if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/$tag.err" ] && cmp -s "$PC" "$(conf_of "$h")" \
     && [ ! -e "$(conf_of "$h").tmp" ]; then
    return 0
  fi
  note "sonraki normal kosu: rc=$RUN_RC, stderr $(grep -c . "$WORK/$tag.err") satir, dosya=P(%.9g) $(cmp -s "$PC" "$(conf_of "$h")" && echo evet || echo HAYIR), .tmp $([ -e "$(conf_of "$h").tmp" ] && echo VAR || echo yok)"
  show_err "$tag"
  return 1
}

# save_case ETIKET ACIKLAMA MP_FAULT REASON TMP_KALIR(0/1) [MP_FAULT_MATCH]
save_case() {
  local tag="$1" desc="$2" spec="$3" reason="$4" tmp_left="$5" match="${6:-}"
  local h c_ok=1 op n
  h="$(prep_home "$tag")"
  local -a extra=(LD_PRELOAD="$SHIM" MP_FAULT="$spec" MP_FAULT_LOG="$WORK/$tag.flog")
  [ -n "$match" ] && extra+=(MP_FAULT_MATCH="$match")
  run_app "$tag" "$h" input_click "${extra[@]}"
  [ "$RUN_RC" -eq 0 ] || { c_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
  n="$(token_count "$tag" reason "$reason")"
  [ "$n" -eq 1 ] || { c_ok=0; note "reason=$reason $n kez (beklenen 1)"; }
  n="$(token_count "$tag" fallback keep_previous_file)"
  [ "$n" -eq 1 ] || { c_ok=0; note "fallback=keep_previous_file $n kez (beklenen 1)"; }
  grep -q '"event":"session_save"' "$WORK/$tag.err" || { c_ok=0; note "session_save olayi yok"; }
  n="$(grep -c . "$WORK/$tag.err")"
  [ "$n" -eq 1 ] || { c_ok=0; note "stderr $n satir (beklenen 1)"; }
  cmp -s "$P" "$(conf_of "$h")" || { c_ok=0; note "ONCEKI DOSYA DEGISTI"; diff "$P" "$(conf_of "$h")" | head -n 4 | sed 's/^/       diff: /'; }
  if [ "$tmp_left" = "1" ]; then
    [ -e "$(conf_of "$h").tmp" ] || { c_ok=0; note ".tmp bekleniyordu (unlink basarisiz) ama yok"; }
    [ "$(find "$h/.config/minepaint" -type f | wc -l)" -eq 2 ] || { c_ok=0; note "session.conf + .tmp disinda dosya var"; }
  else
    [ ! -e "$(conf_of "$h").tmp" ] || { c_ok=0; note ".tmp geride kaldi"; }
    [ "$(find "$h/.config/minepaint" -type f | wc -l)" -eq 1 ] || { c_ok=0; note "session.conf disinda dosya var"; }
  fi
  for op in $(echo "$spec" | tr ',' ' '); do
    op="${op%%:*}"
    n="$(injects "$tag" "$op")"
    [ "$n" -eq 1 ] || { c_ok=0; note "shim: $op enjeksiyonu $n kez (beklenen 1; gunluk $WORK/$tag.flog)"; }
  done
  sanitizer_clean "$tag" || { c_ok=0; note "sanitizer tanisi"; }
  if [ "$c_ok" -eq 1 ]; then
    ok "($tag) $desc: reason=$reason fallback=keep_previous_file tam bir kez, rc=0, P bayt bayt ayni, $([ "$tmp_left" = 1 ] && echo 'yalniz .tmp kaldi (loglanmadi)' || echo '.tmp yok')"
    note "$(cat "$WORK/$tag.err")"
  else
    bad "($tag) $desc"
    show_err "$tag"
  fi
  if reload_ok "$tag" "$h"; then
    ok "($tag) sonraki normal kosu P'yi temiz yukledi (rc=0, bos stderr, cikis = P %.9g bicimi, .tmp yok)"
  else
    bad "($tag) sonraki normal kosu"
  fi
}

# FAULT_TESTS_ONLY=x: yalniz X/GLX/saat senaryolari (hizli yineleme; verify.sh tum senaryolari kosar).
if [ "${FAULT_TESTS_ONLY:-}" != "x" ]; then
# ---------------------------------------------------------------------------------------------- (k0)
H0="$(prep_home k0)"
run_app k0 "$H0" input_click LD_PRELOAD="$SHIM" MP_FAULT_LOG="$WORK/k0.flog"
k_ok=1
[ "$RUN_RC" -eq 0 ] || { k_ok=0; note "rc=$RUN_RC"; }
[ ! -s "$WORK/k0.err" ] || { k_ok=0; note "stderr bos degil"; }
cmp -s "$P" "$(conf_of "$H0")" && { k_ok=0; note "dosya degismedi (kayit gerceklesmedi ya da girdi ulasmadi)"; }
[ ! -e "$(conf_of "$H0").tmp" ] || { k_ok=0; note ".tmp kaldi"; }
nfp="$(calls k0 fputs)"; nfs="$(calls k0 fsync)"; nfl="$(calls k0 fflush)"; nfc="$(calls k0 fclose)"
nrn="$(calls k0 rename)"; nmk="$(calls k0 mkdir)"; nfg="$(calls k0 fgets)"; nfw="$(calls k0 fwrite)"; nul="$(calls k0 unlink)"
[ "$nfp" -eq "$NLINES" ] && [ "$nfs" -eq 1 ] && [ "$nfl" -eq 1 ] && [ "$nfc" -eq 2 ] && [ "$nrn" -eq 1 ] \
  && [ "$nmk" -eq 1 ] && [ "$nfg" -eq $((NLINES + 1)) ] && [ "$nfw" -eq 0 ] && [ "$nul" -eq 0 ] \
  || { k_ok=0; note "beklenmeyen oturum cagri sayilari"; }
if [ "$k_ok" -eq 1 ]; then
  ok "(k0) kontrol (shim yuklu, enjeksiyon yok): rc=0, bos stderr, dosya guncellendi, .tmp yok"
else
  bad "(k0) kontrol"
  show_err k0
fi
note "oturum cagrilari: fgets=$nfg fputs=$nfp (satir $NLINES) fflush=$nfl fsync=$nfs fclose=$nfc rename=$nrn mkdir=$nmk unlink=$nul fwrite=$nfw"

save_case k1 "fputs 1. satirda ENOSPC" "fputs:1" write_failed 0
save_case k2 "fputs 5. satirda ENOSPC" "fputs:5" write_failed 0
save_case k3 "fflush EIO" "fflush:1" sync_failed 0
save_case k4 "fsync EIO" "fsync:1" sync_failed 0
save_case k5 "gecici dosyanin fclose'u EIO (yazim basarili)" "fclose:1" write_failed 0 "session.conf.tmp"
save_case k6 "rename EACCES" "rename:1" rename_failed 0

# (k7) mkdir: ~/.config/minepaint yok ve olusturulamaz -> gecici dosya acilamaz.
H7="$(new_home home_k7)"
run_app k7 "$H7" input_click LD_PRELOAD="$SHIM" MP_FAULT="mkdir:1" MP_FAULT_LOG="$WORK/k7.flog"
k_ok=1
[ "$RUN_RC" -eq 0 ] || { k_ok=0; note "rc=$RUN_RC"; }
[ "$(token_count k7 reason open_tmp_failed)" -eq 1 ] && [ "$(token_count k7 fallback keep_previous_file)" -eq 1 ] \
  || { k_ok=0; note "open_tmp_failed/keep_previous_file tam bir kez degil"; }
[ "$(grep -c . "$WORK/k7.err")" -eq 1 ] || { k_ok=0; note "stderr $(grep -c . "$WORK/k7.err") satir"; }
[ "$(injects k7 mkdir)" -eq 1 ] || { k_ok=0; note "mkdir enjeksiyonu yok"; }
[ ! -e "$H7/.config/minepaint" ] || { k_ok=0; note "dizin olustu"; }
[ -d "$H7/.config" ] || { k_ok=0; note "~/.config olusmadi (yalniz minepaint alt dizini basarisiz olmaliydi)"; }
if [ "$k_ok" -eq 1 ]; then
  ok "(k7) mkdir ~/.config/minepaint EACCES (dizin yok): open_tmp_failed/keep_previous_file tam bir kez, rc=0, dosya/dizin yok"
  note "$(cat "$WORK/k7.err")"
else
  bad "(k7) mkdir"
  show_err k7
fi

# (k8) mkdir hatasi dizin zaten varken: EEXIST yerine EACCES bile olsa kayit basarili (mkdir sonucu yok sayilir).
H8="$(prep_home k8)"
run_app k8 "$H8" input_click LD_PRELOAD="$SHIM" MP_FAULT="mkdir:1" MP_FAULT_LOG="$WORK/k8.flog"
if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/k8.err" ] && ! cmp -s "$P" "$(conf_of "$H8")" \
   && [ ! -e "$(conf_of "$H8").tmp" ] && [ "$(injects k8 mkdir)" -eq 1 ]; then
  ok "(k8) mkdir EACCES ama dizin var: kayit basarili, log yok, rc=0"
else
  bad "(k8) mkdir dizin varken: rc=$RUN_RC"
  show_err k8
fi

save_case k9 "fsync EIO + unlink EACCES (gecici dosya silinemez)" "fsync:1,unlink:1" sync_failed 1

# ---------------------------------------------------------------------------------------------- okuma
HR="$(new_home home_rich)"
run_app rich "$HR" input_rich
R="$WORK/R.conf"
if [ "$RUN_RC" -ne 0 ] || [ ! -s "$(conf_of "$HR")" ] || cmp -s "$D" "$(conf_of "$HR")"; then
  bad "(o*) zengin oturum uretilemedi (rc=$RUN_RC ya da varsayilanla ayni)"
else
  cp "$(conf_of "$HR")" "$R"
  # RF: R'nin renk satiri `%.9g` disi bicimde. Kayit olursa bu satir `%.9g` bicimine (RFC) cevrilir: dosyanin bayt
  # bayt korunmasi "kayit yapilmadi" demektir, RFC'ye donusmesi "R yuklendi ve kayit yapildi" demektir.
  RF="$WORK/RF.conf"; RFC="$WORK/RFC.conf"
  sed 's/^color .*/color 0.1 0.2 0.3/' "$R" > "$RF"
  sed 's/^color .*/color 0.100000001 0.200000003 0.300000012/' "$R" > "$RFC"
  note "R: varsayilandan $(diff "$D" "$R" | grep -c '^>') satir farkli; farkli satirlar: $(diff "$D" "$R" | sed -n 's/^> \([a-z_]*\).*/\1/p' | tr '\n' ' ')"
  # read_home ETIKET [DOSYA] -> icinde DOSYA (varsayilan R) olan HOME
  read_home() {
    local h
    h="$(new_home "home_$1")"
    mkdir -p "$h/.config/minepaint"
    cp "${2:-$R}" "$(conf_of "$h")"
    echo "$h"
  }
  # Shim'siz normal kosu: dosya temiz yuklenir (bos stderr) ve cikista beklenen DOSYA yazilir.
  reload_same() { # reload_same ETIKET HOME DOSYA
    local tag="$1_reload" h="$2" f="$3"
    run_app "$tag" "$h" input_none
    if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/$tag.err" ] && cmp -s "$f" "$(conf_of "$h")" \
       && [ ! -e "$(conf_of "$h").tmp" ]; then
      return 0
    fi
    note "sonraki normal kosu: rc=$RUN_RC, stderr $(grep -c . "$WORK/$tag.err") satir, dosya ayni $(cmp -s "$f" "$(conf_of "$h")" && echo evet || echo HAYIR)"
    show_err "$tag"
    return 1
  }
  # Bastirilmis kayit iddialari: tam beklenen satirlar, dosya bayt bayt ayni, .tmp yok, dizinde tek dosya.
  # expect_kept ETIKET HOME DOSYA SATIR_SAYISI "reason:sayi fallback:sayi ..."
  expect_kept() {
    local tag="$1" h="$2" f="$3" want_lines="$4" pairs="$5" pair key val want n c_ok=1
    [ "$RUN_RC" -eq 0 ] || { c_ok=0; note "rc=$RUN_RC (beklenen 0)"; }
    for pair in $pairs; do
      key="${pair%%=*}"; val="${pair#*=}"; want="${val##*:}"; val="${val%:*}"
      n="$(token_count "$tag" "$key" "$val")"
      [ "$n" -eq "$want" ] || { c_ok=0; note "$key=$val $n kez (beklenen $want)"; }
    done
    n="$(grep -c . "$WORK/$tag.err")"
    [ "$n" -eq "$want_lines" ] || { c_ok=0; note "stderr $n satir (beklenen $want_lines)"; }
    cmp -s "$f" "$(conf_of "$h")" || { c_ok=0; note "ONCEKI DOSYA DEGISTI ($(diff "$f" "$(conf_of "$h")" | grep -c '^>') satir)"; }
    [ ! -e "$(conf_of "$h").tmp" ] || { c_ok=0; note ".tmp olustu (kayit denendi)"; }
    [ "$(find "$h/.config/minepaint" -type f | wc -l)" -eq 1 ] || { c_ok=0; note "session.conf disinda dosya var"; }
    sanitizer_clean "$tag" || { c_ok=0; note "sanitizer tanisi"; }
    [ "$c_ok" -eq 1 ]
  }

  # (o0) kontrol: shim yuklu, enjeksiyon yok.
  H="$(read_home o0)"
  run_app o0 "$H" input_none LD_PRELOAD="$SHIM" MP_FAULT_LOG="$WORK/o0.flog"
  if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/o0.err" ] && cmp -s "$R" "$(conf_of "$H")"; then
    ok "(o0) okuma kontrolu (shim yuklu): R temiz yuklendi, cikista bayt bayt ayni"
  else
    bad "(o0) okuma kontrolu: rc=$RUN_RC stderr=$(grep -c . "$WORK/o0.err")"; show_err o0
  fi

  # (o1) 15. satirda / (o2) ilk satirda okuma hatasi (fgets NULL + ferror): yukleme basarisiz, hicbir satir
  # uygulanmaz, cikistaki kayit bastirilir. Satirlar: session_load failed read_failed + session_save rejected
  # load_failed_earlier (fallback keep_previous_file her birinde: 2).
  for spec in "fgets:15" "fgets:1"; do
    tag="o1"; [ "$spec" = "fgets:1" ] && tag="o2"
    H="$(read_home "$tag" "$RF")"
    run_app "$tag" "$H" input_click LD_PRELOAD="$SHIM" MP_FAULT="$spec" MP_FAULT_LOG="$WORK/$tag.flog"
    c_ok=1
    expect_kept "$tag" "$H" "$RF" 2 "reason=read_failed:1 reason=load_failed_earlier:1 fallback=keep_previous_file:2" || c_ok=0
    grep -q '"event":"session_load","status":"failed"' "$WORK/$tag.err" || { c_ok=0; note "session_load failed satiri yok"; }
    grep -q '"event":"session_save","status":"rejected"' "$WORK/$tag.err" || { c_ok=0; note "session_save rejected satiri yok"; }
    [ "$(injects "$tag" fgets)" -eq 1 ] || { c_ok=0; note "shim: fgets enjeksiyonu $(injects "$tag" fgets) kez"; }
    n="$(calls "$tag" fgets)"
    [ "$n" -eq "${spec#fgets:}" ] || { c_ok=0; note "hatadan sonra okuma surdu: fgets $n cagri (beklenen ${spec#fgets:})"; }
    [ "$(calls "$tag" fputs)" -eq 0 ] && [ "$(calls "$tag" rename)" -eq 0 ] || { c_ok=0; note "kayit denendi (fputs/rename cagrisi var)"; }
    if [ "$c_ok" -eq 1 ]; then
      ok "($tag) $spec okuma hatasi (EIO + ferror): read_failed ve load_failed_earlier tam birer kez, rc=0, onceki dosya bayt bayt ayni, kayit denenmedi"
      note "$(tr '\n' ' ' < "$WORK/$tag.err")"
    else
      bad "($tag) $spec okuma hatasi"; show_err "$tag"
      diff "$RF" "$(conf_of "$H")" | grep '^[<>]' | head -n 6 | sed 's/^/       diff: /'
    fi
    if reload_same "$tag" "$H" "$RFC"; then
      ok "($tag) sonraki normal kosu onceki dosyayi temiz yukledi (rc=0, bos stderr, cikis = onun %.9g bicimi, .tmp yok)"
    else
      bad "($tag) sonraki normal kosu"
    fi
  done

  # Okuma tavani 4096 satir. Dolgu R'nin kendi `group` satiri (gecerli ve R'deki degerle ayni: durumu degistirmez).
  filler="$(grep -m 1 '^group ' "$R")"
  RL="$(wc -l < "$R")"
  T4096="$WORK/T4096.conf"; T4097="$WORK/T4097.conf"
  { cat "$R"; for _ in $(seq $((4096 - RL))); do echo "$filler"; done; } > "$T4096"
  { cat "$T4096"; echo "$filler"; } > "$T4097"
  # (o3) tam 4096 satir: kesilme yok, yukleme tam, kayit izinli (cikista R'nin 25 satirlik bicimi yazilir).
  H="$(read_home o3 "$T4096")"
  run_app o3 "$H" input_none
  if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/o3.err" ] && cmp -s "$R" "$(conf_of "$H")" && [ "$(wc -l < "$T4096")" -eq 4096 ]; then
    ok "(o3) tam 4096 satirlik dosya: kesilme yok, ret yok, kayit yapildi (cikis = R)"
  else
    bad "(o3) 4096 satir: rc=$RUN_RC stderr=$(grep -c . "$WORK/o3.err") cikis=R $(cmp -s "$R" "$(conf_of "$H")" && echo evet || echo HAYIR)"
    show_err o3
  fi
  # (o4) 4097 satir: tavanda kesilme -> too_many_lines/ignore_rest + kayit bastirilir (load_truncated_earlier):
  # dosyanin okunmayan kismi cikista silinmez.
  H="$(read_home o4 "$T4097")"
  run_app o4 "$H" input_click
  if expect_kept o4 "$H" "$T4097" 2 "reason=too_many_lines:1 fallback=ignore_rest:1 reason=load_truncated_earlier:1 fallback=keep_previous_file:1"; then
    ok "(o4) 4097 satir (tavanda kesildi): too_many_lines/ignore_rest ve load_truncated_earlier/keep_previous_file tam birer kez, rc=0, dosya bayt bayt ayni"
    note "$(tr '\n' ' ' < "$WORK/o4.err")"
  else
    bad "(o4) tavanda kesilen dosya"; show_err o4
  fi

  # (o5) okuma akisinin fclose'u EIO (tum satirlar ferror'suz okundu): sonuc fclose'dan once kesinlesir, okuma
  # akisinda bosaltilacak tampon yoktur -> yukleme gecerli, log yok, kayit izinli: cikis = RFC (RF yuklendi ve
  # yazildi; varsayilanlar ya da kismi durum degil).
  H="$(read_home o5 "$RF")"
  run_app o5 "$H" input_none LD_PRELOAD="$SHIM" MP_FAULT="fclose:1" MP_FAULT_LOG="$WORK/o5.flog"
  c_ok=1
  [ "$RUN_RC" -eq 0 ] || { c_ok=0; note "rc=$RUN_RC"; }
  [ ! -s "$WORK/o5.err" ] || { c_ok=0; note "stderr bos degil"; }
  [ "$(injects o5 fclose)" -eq 1 ] && grep -Eq '^inject fclose 1 .*/session\.conf$' "$WORK/o5.flog" \
    || { c_ok=0; note "fclose enjeksiyonu okuma akisinda degil (gunluk $WORK/o5.flog)"; }
  cmp -s "$RFC" "$(conf_of "$H")" || { c_ok=0; note "cikis RFC degil ($(diff "$RFC" "$(conf_of "$H")" | grep -c '^>') satir farkli)"; }
  [ ! -e "$(conf_of "$H").tmp" ] || { c_ok=0; note ".tmp kaldi"; }
  if [ "$c_ok" -eq 1 ]; then
    ok "(o5) okuma akisinin fclose'u EIO: dosya yuklendi, log yok, cikista kayit yapildi (cikis = %f bicimi)"
  else
    bad "(o5) okuma akisi fclose"; show_err o5
  fi
fi
fi # FAULT_TESTS_ONLY

# ---------------------------------------------------------------------------------------------- X/GLX/saat
# x_line ETIKET OLAY NEDEN: ETIKET.err'de "event":"OLAY" ve "reason":"NEDEN" iceren satir sayisi.
x_line() { grep -c -- "\"event\":\"$2\".*\"reason\":\"$3\"" "$WORK/$1.err"; }
input_x_stroke() {
  local w="$1"
  stroke "$w" 100 120 10 4 5
  XDO windowsize "$w" 900 560
  sleep 0.3
}
input_x_space() {
  local w="$1"
  XDO mousemove --window "$w" 300 300
  XDO keydown --window "$w" space
  sleep 0.1
  XDO keyup --window "$w" space
  sleep 0.3
}
# Yakinlastirma (tekerlek yukari 20 kez) + vurus: 3. ve 4. hareket olayi kabukta x = -65535 / 65535 yapilir.
input_x_dab() {
  local w="$1" i
  XDO mousemove --window "$w" 300 300
  for i in $(seq 20); do XDO click 4; done
  stroke "$w" 100 300 10 0 6
  sleep 0.5
}

# x_case ETIKET ACIKLAMA RC OLAY NEDEN GIRDI MP_XFAULT [MP_XEV [MP_XRM]]: beklenen satir TAM bir kez, stderr'de baska
# satir yok, rc beklenen, MP_XFAULT'taki her op uygulama cagrisinda enjekte edildi, MP_XEV'deki her degisiklik tam bir
# kez. MP_XRM: XResourceManagerString enjeksiyonunun dondurdugu dizge (x_shim.c).
x_case() {
  local tag="$1" desc="$2" want_rc="$3" ev="$4" reason="$5" input="$6" spec="$7" xev="${8:-}" xrm="${9:-}" h c_ok=1 op n
  h="$(new_home "home_$tag")"
  local -a extra=(LD_PRELOAD="$XSHIM" MP_XFAULT_LOG="$WORK/$tag.xlog")
  [ -n "$spec" ] && extra+=(MP_XFAULT="$spec")
  [ -n "$xev" ] && extra+=(MP_XEV="$xev")
  [ -n "$xrm" ] && extra+=(MP_XRM="$xrm")
  run_app "$tag" "$h" "$input" "${extra[@]}"
  [ "$RUN_RC" -eq "$want_rc" ] || { c_ok=0; note "rc=$RUN_RC (beklenen $want_rc)"; }
  n="$(x_line "$tag" "$ev" "$reason")"
  [ "$n" -eq 1 ] || { c_ok=0; note "$ev/$reason $n kez (beklenen 1)"; }
  n="$(grep -c . "$WORK/$tag.err")"
  [ "$n" -eq 1 ] || { c_ok=0; note "stderr $n satir (beklenen 1)"; }
  for op in $(echo "$spec" | tr ',' ' '); do
    op="${op%%:*}"
    n="$(grep -c "^inject $op " "$WORK/$tag.xlog" 2> /dev/null || true)"
    [ "$n" -ge 1 ] || { c_ok=0; note "shim: $op enjeksiyonu yok (gunluk $WORK/$tag.xlog)"; }
  done
  for op in $(echo "$xev" | tr ',' ' '); do
    op="${op%%@*}"
    n="$(grep -c "^mutate $op " "$WORK/$tag.xlog" 2> /dev/null || true)"
    [ "$n" -eq 1 ] || { c_ok=0; note "shim: $op degisikligi $n kez (beklenen 1)"; }
  done
  sanitizer_clean "$tag" || { c_ok=0; note "sanitizer tanisi"; }
  if [ "$c_ok" -eq 1 ]; then
    ok "($tag) $desc: $ev/$reason tam bir kez, rc=$want_rc"
    note "$(cat "$WORK/$tag.err")"
  else
    bad "($tag) $desc"
    show_err "$tag"
  fi
}

x_case x1 "XMapWindow 0 dondurdu" 0 x_map_window unexpected_return input_none XMapWindow
x_case x2 "XStoreName 0 dondurdu" 0 x_store_name unexpected_return input_none XStoreName
x_case x3 "XSetWMProtocols basarisiz" 0 wm_protocols set_protocols_failed input_none XSetWMProtocols
x_case x4 "XFree(XVisualInfo) 0 dondurdu" 0 x_free unexpected_return input_none XFree:1
x_case x5 "XI2 taramasinda etiket atomunun XFree'si 0 dondurdu" 0 xi2_scan unexpected_return input_none XFree:2
x_case x6 "XDefineCursor 0 dondurdu" 0 x_define_cursor unexpected_return input_none XDefineCursor
x_case x7 "XFreeCursor 0 dondurdu" 0 x_free_cursor unexpected_return input_none XFreeCursor
x_case x8 "XDestroyWindow 0 dondurdu" 0 x_destroy_window unexpected_return input_none XDestroyWindow
x_case x9 "XCloseDisplay 1 dondurdu" 0 x_close_display unexpected_return input_none XCloseDisplay
x_case x10 "XNextEvent 1 dondurdu (2. olay)" 0 x_next_event unexpected_return input_none XNextEvent:2
x_case x11 "XPeekEvent 0 dondurdu (bosluk birakma bakisi)" 0 x_peek_event unexpected_return input_x_space XPeekEvent
x_case x12 "XPending -1 dondurdu (4. kare)" 0 x_pending negative_count input_none XPending:4
# Arka uca ozgu vakalar: ikilinin bagladigi pencere yuzeyi (GLX ya da XPutImage) sembol tablosundan okunur.
if nm -D "$BIN" | grep -q ' glXChooseVisual'; then
x_case x13 "glXMakeCurrent(None) False dondurdu (kapanis)" 0 glx_release make_current_none_failed input_none glXMakeCurrentNone
x_case x14 "glXChooseVisual NULL" 1 glx_visual no_matching_visual input_none glXChooseVisual
x_case x15 "glXCreateContext NULL" 1 glx_context create_failed input_none glXCreateContext
x_case x16 "glXMakeCurrent False (kurulum)" 1 glx_make_current make_current_failed input_none glXMakeCurrent
else
x_case y1 "XGetVisualInfo NULL (24 bit TrueColor yok)" 1 cpu_visual no_matching_visual input_none XGetVisualInfo
x_case y2 "XCreateGC NULL" 1 cpu_surface gc_failed input_none XCreateGC
x_case y3 "XFreeGC 0 dondurdu (kapanis); XPutImage 1 dondurdu (2. gonderim: sonraki kare tam gonderilir)" 0 x_free unexpected_return \
  input_none XFreeGC,XPutImage:2

# --- Kosarken bellek yetmezligi (tests/fault/mem_shim.c): uygulama kapanmaz, yalniz kaydiramaz ---
MSHIM="$WORK/mem_shim.so"
if ! clang -shared -fPIC -O1 -Wall -Wextra -Werror -o "$MSHIM" "$ROOT/tests/fault/mem_shim.c" > "$WORK/mshim.log" 2>&1; then
  echo "fault_tests: HATA: mem_shim derlenemedi"; head -n 20 "$WORK/mshim.log"; exit 1
fi
mem_count() { grep -c "^$2\$" "$WORK/$1/log" 2> /dev/null || true; }
pan_by() { # orta dugme: 300 300'den dx dy kadar, 10 adimda
  local w="$1" i
  XDO mousemove --window "$w" 300 300
  XDO mousedown 2
  for i in $(seq 10); do XDO mousemove --window "$w" $((300 + $2 * i / 10)) $((300 + $3 * i / 10)); done
  XDO mouseup 2
  sleep 0.2
}
# (m1) uc uzun kaydirma: bellek yokken (duvara dayanir, cizilir, geri kaydirilir), bellek gelince (gecer), yine yokken.
# Bos kareler birbirinin aynisidir: bos tuvalde kaydirmak bellek istemez, her kaydirmadan once cizilir.
input_mem_pan() {
  local w="$1" i
  stroke "$w" 200 300 12 4 10
  touch "$WORK/m1/tile"
  for i in 1 2 3 4 5; do pan_by "$w" 500 0; done
  M1_HELD="$(mem_count m1 "call tile")"
  stroke "$w" 200 300 12 4 10
  M1_DRAWN="$(mem_count m1 "call tile")"
  pan_by "$w" -300 0
  rm "$WORK/m1/tile"
  for i in 1 2 3 4 5; do pan_by "$w" 500 0; done
  M1_FREE="$(mem_count m1 "call tile")"
  stroke "$w" 200 300 12 4 10
  touch "$WORK/m1/tile"
  for i in 1 2 3 4 5; do pan_by "$w" 0 500; done
  kill -0 "$APP_PID" 2> /dev/null && M1_ALIVE=1
}
mkdir -p "$WORK/m1" "$WORK/m2"
M1_HELD=0 M1_DRAWN=0 M1_FREE=0 M1_ALIVE=0
run_app m1 "$(new_home home_m1)" input_mem_pan LD_PRELOAD="$MSHIM" MP_MEM_DIR="$WORK/m1"
n="$(x_line m1 canvas_memory tile_reserve)"
if [ "$RUN_RC" -eq 0 ] && [ "$M1_ALIVE" -eq 1 ] && [ "$n" -eq 2 ] && [ "$(grep -c . "$WORK/m1.err")" -eq 2 ] \
   && [ "$M1_HELD" -ge 9 ] && [ "$M1_DRAWN" -eq "$M1_HELD" ] && [ "$M1_FREE" -gt "$M1_DRAWN" ] \
   && [ "$(mem_count m1 "inject tile")" -ge 2 ]; then
  ok "(m1) tile bellegi yetmedi: uygulama calisir, kaydirma durur, cizim bellek istemeden surer; bellek gelince kaydirma surer; canvas_memory/tile_reserve tikaniklik basina bir kez (2), rc=0"
  note "$(head -n 1 "$WORK/m1.err")"
else
  bad "(m1) tile bellegi yetmezligi: rc=$RUN_RC canli=$M1_ALIVE satir=$n istek=$M1_HELD/$M1_DRAWN/$M1_FREE ret=$(mem_count m1 "inject tile")"
  show_err m1
fi

# (m2) pencere buyurken goruntu bellegi yetmez (eski boyutla cizilir), sonra gelir.
input_mem_resize() {
  local w="$1"
  touch "$WORK/m2/image"
  XDO windowsize "$w" 1200 780
  sleep 0.4
  stroke "$w" 200 300 12 4 10
  M2_SHORT="$(mem_count m2 "inject image")"
  rm "$WORK/m2/image"
  sleep 0.3
  M2_DONE="$(mem_count m2 "call image")"
  kill -0 "$APP_PID" 2> /dev/null && M2_ALIVE=1
}
M2_SHORT=0 M2_DONE=0 M2_ALIVE=0
run_app m2 "$(new_home home_m2)" input_mem_resize LD_PRELOAD="$MSHIM" MP_MEM_DIR="$WORK/m2"
n="$(x_line m2 surface_memory image_alloc)"
if [ "$RUN_RC" -eq 0 ] && [ "$M2_ALIVE" -eq 1 ] && [ "$n" -eq 1 ] && [ "$(grep -c . "$WORK/m2.err")" -eq 1 ] \
   && [ "$M2_SHORT" -ge 2 ] && [ "$M2_DONE" -ge 4 ]; then
  ok "(m2) pencere goruntusunun bellegi yetmedi: eski boyutla cizilir, bellek gelince yeni boyuta gecer; surface_memory/image_alloc bir kez, rc=0"
  note "$(cat "$WORK/m2.err")"
else
  bad "(m2) goruntu bellegi yetmezligi: rc=$RUN_RC canli=$M2_ALIVE satir=$n ret=$M2_SHORT istek=$M2_DONE"
  show_err m2
fi
fi
x_case x17 "XQueryExtension(XInputExtension) False" 0 xi2_init no_extension input_none XQueryExtension
x_case x18 "XIQueryVersion 2.2 ve 2.0 BadRequest" 0 xi2_init version_below_2_0 input_none XIQueryVersion:0
x_case x19 "XISelectEvents BadValue" 0 xi2_init select_events input_none XISelectEvents
x_case x20 "clock_gettime -1 (5. saat okumasi)" 0 clock_read clock_gettime_failed input_none clock_gettime:5
x_case x21 "nanosleep EINTR (3. kare uykusu)" 0 frame_sleep interrupted input_none nanosleep:3

x_case e1 "MotionNotify x = 70000 (konum araligi disi)" 0 x_event coord_out_of_range input_x_stroke "" motion_x@2=70000
x_case e2 "ConfigureNotify width = 70000 (boyut araligi disi)" 0 x_event coord_out_of_range input_x_stroke "" configure_w@1=70000
x_case e3 "ButtonPress time = 2^32 (CARD32 disi X zamani)" 0 x_event coord_out_of_range input_x_stroke "" button_time@1=4294967296
x_case e4 "MotionNotify time = 2^32 (CARD32 disi X zamani)" 0 x_event coord_out_of_range input_x_stroke "" motion_time@2=4294967296
x_case e5 "ButtonPress button = 2^31 (INT_MAX ustu buton)" 0 x_event coord_out_of_range input_x_stroke "" button_button@1=2147483648
x_case e6 "ClientMessage data.l[0] = 2^32 (CARD32 disi atom)" 0 x_event coord_out_of_range input_x_stroke "" motion_client@2=4294967296
x_case e7 "ClientMessage data.l[0] = -1 (CARD32 disi atom)" 0 x_event coord_out_of_range input_x_stroke "" motion_client@3=-1

x_case r1 "XResourceManagerString NULL (kaynak veritabani yok)" 0 ui_scale xft_dpi_missing input_none XResourceManagerString
x_case r2 "kaynak dizgesinde Xft.dpi satiri yok" 0 ui_scale xft_dpi_missing input_none XResourceManagerString "" \
  'Xft.antialias:\t1\nXft.hinting:\t1\nXcursor.size:\t24'
x_case r3 "Xft.dpi: 960 (q = 40, aralik [4, 12] disi)" 0 ui_scale xft_dpi_out_of_range input_none XResourceManagerString "" \
  'Xft.antialias:\t1\nXft.dpi:\t960\n'
x_case r4 "Xft.dpi: 20 (q = 1, aralik [4, 12] disi)" 0 ui_scale xft_dpi_out_of_range input_none XResourceManagerString "" \
  'Xft.dpi: 20'

# (r0) Xft.dpi: 192 (q = 8) kabul: log yok, enjeksiyon tam bir kez, rc=0.
H="$(new_home home_r0)"
run_app r0 "$H" input_none LD_PRELOAD="$XSHIM" MP_XFAULT=XResourceManagerString MP_XRM='Xft.antialias:\t1\nXft.dpi:\t192\n' \
  MP_XFAULT_LOG="$WORK/r0.xlog"
n="$(grep -c '^inject XResourceManagerString ' "$WORK/r0.xlog" 2> /dev/null || true)"
if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/r0.err" ] && [ "$n" -eq 1 ] && sanitizer_clean r0; then
  ok "(r0) Xft.dpi: 192 (q = 8) kabul: enjeksiyon 1 kez, bos stderr, rc=0"
else
  bad "(r0) Xft.dpi: 192: rc=$RUN_RC, enjeksiyon $n (beklenen 1), stderr $(grep -c . "$WORK/r0.err") satir"
  show_err r0
fi

# (e0) sinir degerleri aralik icinde: hicbir olay reddedilmez (bos stderr).
H="$(new_home home_e0)"
E0="motion_x@2=65535,motion_y@3=-65535,motion_time@4=4294967295,button_time@1=4294967295,button_button@1=2147483647"
E0="$E0,configure_w@1=65535,motion_client@5=4294967295"
run_app e0 "$H" input_x_stroke LD_PRELOAD="$XSHIM" MP_XEV="$E0" MP_XFAULT_LOG="$WORK/e0.xlog"
n="$(grep -c '^mutate ' "$WORK/e0.xlog" 2> /dev/null || true)"
if [ "$RUN_RC" -eq 0 ] && [ ! -s "$WORK/e0.err" ] && [ "$n" -eq 7 ] && sanitizer_clean e0; then
  ok "(e0) sinir degerleri (x 65535, y -65535, zaman 2^32-1, buton 2^31-1, genislik 65535, atom 2^32-1): 7 degisiklik, bos stderr, rc=0"
else
  bad "(e0) sinir degerleri: rc=$RUN_RC, degisiklik $n (beklenen 7), stderr $(grep -c . "$WORK/e0.err") satir"
  show_err e0
fi

# (d1) dab_limit kabuk katmani: kucuk firca (size -2), yumusatma 0, yakinlastirilmis tuval, dev hareketler.
HDL="$(new_home home_d1)"
mkdir -p "$HDL/.config/minepaint"
sed -e 's/^size .*/size -2.000000/' -e 's/^smooth .*/smooth 0.000000/' "$D" > "$(conf_of "$HDL")"
run_app d1 "$HDL" input_x_dab LD_PRELOAD="$XSHIM" MP_XEV="motion_x@3=-65535,motion_x@4=65535" MP_XFAULT_LOG="$WORK/d1.xlog"
n="$(x_line d1 dab_limit max_dabs_per_motion)"
nl="$(grep -c . "$WORK/d1.err")"
nm="$(grep -c '^mutate motion_x ' "$WORK/d1.xlog" 2> /dev/null || true)"
if [ "$RUN_RC" -eq 0 ] && [ "$n" -ge 1 ] && [ "$nl" -eq "$n" ] && [ "$nm" -eq 2 ] && sanitizer_clean d1; then
  ok "(d1) dev hareket (x -65535 -> 65535, yakinlastirilmis tuval): dab_limit/max_dabs_per_motion $n kez (kare basina en cok bir), baska satir yok, rc=0"
  note "$(head -n 1 "$WORK/d1.err")"
else
  bad "(d1) dab_limit kabuk katmani: rc=$RUN_RC, dab_limit $n kez, stderr $nl satir, degisiklik $nm"
  show_err d1
fi

echo "fault_tests: total=$total fail=$fail"
[ "$fail" -eq 0 ]
