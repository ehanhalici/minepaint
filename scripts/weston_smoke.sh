#!/usr/bin/env bash
# Wayland duman testi: GERCEK minepaint ikilisi (wayland) GERCEK bir bilesimcide (weston, kiosk kabugu) kosar; weston ozel bir Xvfb'de
# pencere olarak acilir ve girdi xdotool ile verilir. Pencere 1000x600 ve tam ekrandir: noktalar scripts/app_smoke.sh ile aynidir.
#
# Kullanim: scripts/weston_smoke.sh <ikili> [<asan-ikili>]
# weston, Xvfb, xdotool ya da xwd yoksa ATLANIR (acik ileti, cikis 0). Her kosu kendi gecici HOME ve XDG_RUNTIME_DIR'inde; gercek
# oturuma ve :0'a dokunulmaz.
#   (a) cizgiler + kenar cubugu tiklamalari + Escape: rc=0, bos stderr, oturum yazildi ve varsayilandan farkli
#   (b) ayni HOME ile girdisiz ikinci kosu: dosya bayt bayt ayni
#   (h) geri al / yinele: A vurus oncesi, B sonrasi, C ctrl+z, D ctrl+shift+z: A != B, C == A, D == B (bayt bayt)
#   (e) (a) girdisi <asan-ikili> ile: sanitizer sessiz
#   (p) weston'in protokol gunlugunde istemciye giden wl_display.error yok
set -u
BIN="${1:-}"; ASAN_BIN="${2:-$BIN}"
if [ ! -x "$BIN" ] || [ ! -x "$ASAN_BIN" ]; then echo "kullanim: scripts/weston_smoke.sh <ikili> [<asan-ikili>]" >&2; exit 2; fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_ASAN_ENV_APP
BIN="$(realpath "$BIN")"; ASAN_BIN="$(realpath "$ASAN_BIN")"
missing=""
for t in weston Xvfb xdotool xwd; do command -v "$t" > /dev/null 2>&1 || missing="$missing $t"; done
if [ -n "$missing" ]; then
  echo "weston_smoke: ATLANDI: PATH'te yok:$missing"
  echo "  calistirmak icin: nix-shell -p xdotool xorg.xwd --run \"nix-shell --run 'bash scripts/weston_smoke.sh $BIN'\""
  exit 0
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-weston.XXXXXX")"
# sun_path 108 bayttir: soket yolu /proc/self/cwd uzerinden verilir, gecici dizin ne kadar uzun olursa olsun sigar.
mkdir -m 700 "$WORK/run"
XVFB_PID=""; WESTON_PID=""; APP_PID=""
cleanup() {
  for p in $APP_PID $WESTON_PID $XVFB_PID; do kill "$p" 2> /dev/null; wait "$p" 2> /dev/null; done
  if [ "${APP_SMOKE_KEEP:-0}" = "1" ]; then echo "weston_smoke: calisma dizini korundu: $WORK"; else rm -rf "$WORK"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM
total=0; fail=0
ok() { total=$((total + 1)); echo "ok   $1"; }
bad() { total=$((total + 1)); fail=$((fail + 1)); echo "FAIL $1"; }

for n in $(seq 270 330); do
  if [ -e "/tmp/.X$n-lock" ] || [ -e "/tmp/.X11-unix/X$n" ]; then continue; fi
  break
done
export DISPLAY=":$n"
Xvfb "$DISPLAY" -screen 0 1280x800x24 -nolisten tcp -noreset > "$WORK/xvfb.log" 2>&1 & XVFB_PID=$!
for _ in $(seq 50); do xdotool getdisplaygeometry > /dev/null 2>&1 && break; sleep 0.1; done
( cd "$WORK/run" && XDG_RUNTIME_DIR=/proc/self/cwd WAYLAND_DEBUG=server exec weston --backend=x11 --width=1000 --height=600 \
    --socket=wl-smoke --idle-time=0 --shell=kiosk --renderer=pixman --no-config ) > "$WORK/weston.log" 2>&1 & WESTON_PID=$!
for _ in $(seq 100); do [ -S "$WORK/run/wl-smoke" ] && break; kill -0 "$WESTON_PID" 2> /dev/null || break; sleep 0.1; done
if [ ! -S "$WORK/run/wl-smoke" ]; then echo "weston_smoke: HATA: weston baslamadi"; tail -n 15 "$WORK/weston.log"; exit 1; fi
WIN=""
for _ in $(seq 50); do WIN="$(sed -n 's/.*x11 output 1000x600, window id \([0-9]*\).*/\1/p' "$WORK/weston.log" | head -n 1)"; [ -n "$WIN" ] && break; sleep 0.1; done
if [ -z "$WIN" ]; then echo "weston_smoke: HATA: weston penceresi yok"; exit 1; fi

XDO() { xdotool "$@" >> "$WORK/xdotool.log" 2>&1; }
click() { XDO mousemove --window "$WIN" "$1" "$2"; sleep 0.05; XDO mousedown 1; sleep 0.05; XDO mouseup 1; sleep 0.05; }
stroke() { # x y dx dy adim
  local i
  XDO mousemove --window "$WIN" "$1" "$2"; XDO mousedown 1
  for i in $(seq "$5"); do XDO mousemove --window "$WIN" $(($1 + $3 * i)) $(($2 + $4 * i)); sleep 0.01; done
  XDO mouseup 1; sleep 0.1
}
# Imleci bilesimci goruntuye cizer: her goruntude ayni yerde durur.
snap() { XDO mousemove --window "$WIN" 600 500; sleep 0.6; xwd -id "$WIN" -silent -out "$WORK/$1.xwd" >> "$WORK/xwd.log" 2>&1; }
input_none() { sleep 0.3; }
input_basic() { stroke 120 150 12 4 20; click 943 65; click 897 527; click 900 286; stroke 500 100 -5 10 30; }
input_undo() { snap A; stroke 200 200 10 6 25; snap B; XDO key ctrl+z; snap C; XDO key ctrl+shift+z; snap D; }

RC=0
run() { # etiket home girdi ikili [ortam...]
  local tag="$1" home="$2" input="$3" bin="$4" i; shift 4
  mkdir -p "$home"
  ( cd "$WORK/run" && exec env -u DISPLAY HOME="$home" XDG_RUNTIME_DIR=/proc/self/cwd WAYLAND_DISPLAY=wl-smoke "$@" "$bin" ) \
    > "$WORK/$tag.out" 2> "$WORK/$tag.err" & APP_PID=$!
  sleep 1.2; XDO windowfocus "$WIN"; XDO mousemove --window "$WIN" 400 300; sleep 0.2
  "$input"
  XDO key Escape
  for i in $(seq 100); do kill -0 "$APP_PID" 2> /dev/null || break; sleep 0.1; done
  kill -9 "$APP_PID" 2> /dev/null
  wait "$APP_PID" 2> /dev/null; RC=$?; APP_PID=""
}
conf() { echo "$1/.config/minepaint/session.conf"; }
clean() { [ "$RC" -eq 0 ] && [ ! -s "$WORK/$1.err" ]; }
why() { echo "     rc=$RC"; head -n 6 "$WORK/$1.err" | sed 's/^/     stderr: /'; }

run def "$WORK/h0" input_none "$BIN"
run a "$WORK/h1" input_basic "$BIN"
if clean a && [ -s "$(conf "$WORK/h1")" ] && ! cmp -s "$(conf "$WORK/h0")" "$(conf "$WORK/h1")"; then ok "(a) cizim ve kenar cubugu: rc=0, bos stderr, oturum yazildi"
else bad "(a) cizim ve kenar cubugu"; why a; fi
cp "$(conf "$WORK/h1")" "$WORK/saved.conf" 2> /dev/null
run b "$WORK/h1" input_none "$BIN"
if clean b && cmp -s "$WORK/saved.conf" "$(conf "$WORK/h1")"; then ok "(b) ikinci kosu: oturum bayt bayt ayni"; else bad "(b) ikinci kosu"; why b; fi
run h "$WORK/h2" input_undo "$BIN"
if clean h && [ -s "$WORK/A.xwd" ] && ! cmp -s "$WORK/A.xwd" "$WORK/B.xwd" && cmp -s "$WORK/A.xwd" "$WORK/C.xwd" && cmp -s "$WORK/B.xwd" "$WORK/D.xwd"
then ok "(h) geri al ve yinele: ekran bayt bayt ayni"; else bad "(h) geri al ve yinele"; why h; fi
run e "$WORK/h3" input_basic "$ASAN_BIN" "${MP_ASAN_ENV_APP[@]}"
what="sanitizer ikilisi: rc=0, bos stderr"; [ "$ASAN_BIN" != "$BIN" ] || what="ayni ikiliyle yineleme: rc=0, bos stderr (ASan ikilisi verilmedi: sanitizer iddiasi atlandi)"
if clean e; then ok "(e) $what"; else bad "(e) $what"; why e; fi
if ! grep -q 'wl_display[@#][0-9]*\.error' "$WORK/weston.log" && grep -q 'xdg_toplevel' "$WORK/weston.log"; then ok "(p) weston protokol hatasi bildirmedi"
else bad "(p) weston protokol hatasi"; grep 'wl_display[@#][0-9]*\.error' "$WORK/weston.log" | head -n 3; fi
echo "weston_smoke: total=$total fail=$fail"
[ "$fail" -eq 0 ]
