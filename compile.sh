#!/usr/bin/env bash
# Kullanim: compile.sh -r|-d [linux|windows] [gl|cpu|musl|dx] [x11|wayland] [-march=<islemci>]   (-r: Release, -d: Debug)
# Sozcuklerin sirasi onemsizdir; her eksenden en cok bir tane yazilir.
# Hedef:
#   linux    varsayilan
#   windows  Windows 10+ icin minepaint.exe (kisa adi: win); ortami windows.nix (kabugu betik acar), derlenen program
#            wine64 ile calistirilir. Dizin adina -win eklenir.
# Cizim:
#   gl    OpenGL (linux'ta varsayilan)          -> build/
#   cpu   libGL'siz, cizim CPU'da; iki hedefte de -> build-cpu/, build-cpu-win/
#   musl  cpu arka ucu, musl'e statik tek ikili (yalniz linux) -> build-musl/ (ortami musl.nix; nix-shell'i betik acar)
#   dx    Direct3D 11 (yalniz windows, orada varsayilan) -> build-win/
# Pencere (yalniz linux):
#   x11      pencere ve girdi Xlib + XInput2 ile (varsayilan)
#   wayland  pencere ve girdi dogrudan Wayland protokoluyle (kutuphanesiz) -> dizin adina -wayland eklenir
# -march=<islemci>  clang islemci adi (varsayilan linux'ta native: derleyen makine, windows'ta x86-64-v3); baska makineye
#                   verilecek ikili icin or. -march=x86-64-v3 (taban). Her arka uc ve her derleme turu icin gecerlidir.
# Once secilen birlesimin tip denetimi (verify.sh --types), sonra build, sonra calistirma. Kapilar ve testler burada
# KOSMAZ: scripts/verify.sh.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"

usage() {
  [ -z "${1:-}" ] || echo "HATA: $1" >&2
  echo "Usage: compile.sh -r|-d [linux|windows] [gl|cpu|musl|dx] [x11|wayland] [-march=<islemci>]" >&2
  echo "  -r: Release build" >&2
  echo "  -d: Debug build" >&2
  echo "  hedef:   linux (varsayilan); windows: minepaint.exe" >&2
  echo "  cizim:   linux: gl (varsayilan), cpu (libGL'siz), musl (cpu + statik tek ikili); windows: dx (varsayilan), cpu" >&2
  echo "  pencere: yalniz linux: x11 (varsayilan), wayland" >&2
  echo "  -march=<islemci>: clang islemci adi (varsayilan linux: native, windows: x86-64-v3; or. znver4)" >&2
  exit 1
}

case "${1:-}" in
  -r) BUILD_TYPE=Release ;;
  -d) BUILD_TYPE=Debug ;;
  *) usage ;;
esac
shift
TARGET="" BACKEND="" WINDOW="" MARCH=""
for arg in "$@"; do
  case "$arg" in
    -march=?*) MARCH="${arg#-march=}" ;;
    linux|windows|win) [ -z "$TARGET" ] || usage "iki hedef yazildi"; TARGET="$arg" ;;
    gl|cpu|musl|dx) [ -z "$BACKEND" ] || usage "iki cizim arka ucu yazildi"; BACKEND="$arg" ;;
    x11|wayland) [ -z "$WINDOW" ] || usage "iki pencere sistemi yazildi"; WINDOW="$arg" ;;
    *) usage "bilinmeyen secenek: $arg" ;;
  esac
done
[ "$TARGET" != win ] || TARGET=windows
TARGET="${TARGET:-linux}"
if [ "$TARGET" = windows ]; then
  # Baska makineye verilecek ikili: varsayilan taban islemcidir.
  BACKEND="${BACKEND:-dx}" MARCH="${MARCH:-x86-64-v3}"
  case "$BACKEND" in dx|cpu) ;; *) usage "$BACKEND windows'ta yok (dx ya da cpu)" ;; esac
  [ -z "$WINDOW" ] || usage "$WINDOW windows'ta yok"
  WINDOW=win32 SUFFIX=-win
else
  BACKEND="${BACKEND:-gl}" MARCH="${MARCH:-native}" WINDOW="${WINDOW:-x11}"
  [ "$BACKEND" != dx ] || usage "dx yalniz windows'ta var"
  case "$WINDOW" in x11) SUFFIX="" ;; *) SUFFIX="-$WINDOW" ;; esac
fi
case "$BACKEND" in
  gl|dx) DIR="build$SUFFIX"; OPTS=("-DMINEPAINT_BACKEND=$BACKEND") ;;
  cpu) DIR="build-cpu$SUFFIX"; OPTS=(-DMINEPAINT_BACKEND=cpu) ;;
  musl) DIR="build-musl$SUFFIX"; OPTS=(-DMINEPAINT_BACKEND=cpu -DMINEPAINT_MUSL=ON) ;;
esac
OPTS+=("-DMINEPAINT_WINDOW=$WINDOW")
# Yanlis ad denetimden ve derlemeden once durur.
clang "-march=$MARCH" -dM -E -x c /dev/null > /dev/null || { echo "HATA: -march=$MARCH clang'da yok" >&2; exit 1; }
OPTS+=("-DMINEPAINT_MARCH=$MARCH")

# OPTS[0]: -DMINEPAINT_BACKEND=<cizim> (musl -> cpu).
MINEPAINT_BACKEND="${OPTS[0]#*=}" MINEPAINT_WINDOW="$WINDOW" bash "$ROOT/scripts/verify.sh" --types
BUILD=(cmake -S "$ROOT" -B "$ROOT/$DIR" -DCMAKE_BUILD_TYPE="$BUILD_TYPE" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "${OPTS[@]}")
JOBS="${MP_BUILD_JOBS:-8}"   # verify.sh ile ayni tavan
case "$JOBS" in ""|*[!0-9]*) echo "HATA: MP_BUILD_JOBS=$JOBS sayi olmali" >&2; exit 1 ;; esac
if [ "$TARGET" = windows ]; then
  nix-shell "$ROOT/windows.nix" --run "$(printf '%q ' "${BUILD[@]}") && cmake --build $(printf '%q' "$ROOT/$DIR") -j$JOBS && cd $(printf '%q' "$ROOT/$DIR") && \"\$MINEPAINT_WINE\" ./minepaint.exe"
  exit 0
elif [ "$BACKEND" = musl ]; then
  nix-shell --pure "$ROOT/musl.nix" --argstr window "$WINDOW" --run "$(printf '%q ' "${BUILD[@]}") && cmake --build $(printf '%q' "$ROOT/$DIR") -j$JOBS"
else
  "${BUILD[@]}"
  cmake --build "$ROOT/$DIR" "-j$JOBS"
fi
cd "$ROOT/$DIR"
./minepaint
