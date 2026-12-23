#!/usr/bin/env bash
# Kullanim: compile.sh -r|-d [gl|cpu|musl|dx] [x11|wayland|win] [-march=<islemci>]   (-r: Release, -d: Debug)
#   gl    OpenGL arka ucu (varsayilan)          -> build/
#   cpu   libGL'siz, cizim CPU'da               -> build-cpu/
#   musl  cpu arka ucu, musl'e statik tek ikili -> build-musl/ (ortami musl.nix; nix-shell'i betik acar)
#   x11      pencere ve girdi Xlib + XInput2 ile (varsayilan)
#   wayland  pencere ve girdi dogrudan Wayland protokoluyle (kutuphanesiz) -> dizin adina -wayland eklenir
#   win      Windows 10+ icin minepaint.exe: dx (Direct3D 11, varsayilan) ya da cpu -> build-win/, build-cpu-win/; ortami
#            windows.nix (kabugu betik acar). Varsayilan islemci x86-64-v3; derlenen program wine64 ile calistirilir.
#   -march=<islemci>  clang islemci adi (varsayilan native: derleyen makine); baska makineye verilecek ikili icin or.
#                     -march=x86-64-v3 (taban). Her arka uc ve her derleme turu icin gecerlidir.
# Once statik tip denetimi (verify.sh --no-build), sonra build, sonra calistirma.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"

usage() {
  echo "Usage: compile.sh -r|-d [gl|cpu|musl|dx] [x11|wayland|win] [-march=<islemci>]" >&2
  echo "  -r: Release build" >&2
  echo "  -d: Debug build" >&2
  echo "  gl (varsayilan): OpenGL; cpu: libGL'siz; musl: cpu + statik tek ikili; dx: Direct3D 11 (win'de varsayilan)" >&2
  echo "  x11 (varsayilan) ya da wayland: pencere sistemi; win: Windows icin .exe (dx ya da cpu)" >&2
  echo "  -march=<islemci>: clang islemci adi (varsayilan native; or. x86-64-v3, znver4)" >&2
  exit 1
}

case "${1:-}" in
  -r) BUILD_TYPE=Release ;;
  -d) BUILD_TYPE=Debug ;;
  *) usage ;;
esac
shift
TARGET="" WINDOW="" MARCH=""
for arg in "$@"; do
  case "$arg" in
    -march=?*) MARCH="${arg#-march=}" ;;
    gl|cpu|musl|dx) [ -z "$TARGET" ] || usage; TARGET="$arg" ;;
    x11|wayland|win) [ -z "$WINDOW" ] || usage; WINDOW="$arg" ;;
    *) usage ;;
  esac
done
WINDOW="${WINDOW:-x11}"
# Windows: baska makineye verilecek ikili (taban islemci); pencere ve cizim eksenleri birbirine baglidir.
if [ "$WINDOW" = win ]; then
  TARGET="${TARGET:-dx}" MARCH="${MARCH:-x86-64-v3}"
  case "$TARGET" in dx|cpu) ;; *) usage ;; esac
elif [ "$TARGET" = dx ]; then
  usage
fi
TARGET="${TARGET:-gl}" MARCH="${MARCH:-native}"
case "$TARGET" in
  dx) DIR=build; OPTS=(-DMINEPAINT_BACKEND=dx) ;;
  gl) DIR=build; OPTS=(-DMINEPAINT_BACKEND=gl) ;;
  cpu) DIR=build-cpu; OPTS=(-DMINEPAINT_BACKEND=cpu) ;;
  musl) DIR=build-musl; OPTS=(-DMINEPAINT_BACKEND=cpu -DMINEPAINT_MUSL=ON) ;;
esac
case "$WINDOW" in win) OPTS+=(-DMINEPAINT_WINDOW=win32) ;; *) OPTS+=("-DMINEPAINT_WINDOW=$WINDOW") ;; esac
[ "$WINDOW" = x11 ] || DIR="$DIR-$WINDOW"
# Yanlis ad uzun denetimden once durur; T008 (yigin siniri) derlenen islemciyle olculur.
clang "-march=$MARCH" -dM -E -x c /dev/null > /dev/null || { echo "HATA: -march=$MARCH clang'da yok" >&2; exit 1; }
export MINEPAINT_MARCH="$MARCH"
OPTS+=("-DMINEPAINT_MARCH=$MARCH")

bash "$ROOT/scripts/verify.sh" --no-build
BUILD=(cmake -S "$ROOT" -B "$ROOT/$DIR" -DCMAKE_BUILD_TYPE="$BUILD_TYPE" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "${OPTS[@]}")
if [ "$WINDOW" = win ]; then
  nix-shell "$ROOT/windows.nix" --run "$(printf '%q ' "${BUILD[@]}") && cmake --build $(printf '%q' "$ROOT/$DIR") && cd $(printf '%q' "$ROOT/$DIR") && \"\$MINEPAINT_WINE\" ./minepaint.exe"
  exit 0
elif [ "$TARGET" = musl ]; then
  nix-shell --pure "$ROOT/musl.nix" --argstr window "$WINDOW" --run "$(printf '%q ' "${BUILD[@]}") && cmake --build $(printf '%q' "$ROOT/$DIR")"
else
  "${BUILD[@]}"
  cmake --build "$ROOT/$DIR"
fi
cd "$ROOT/$DIR"
./minepaint
