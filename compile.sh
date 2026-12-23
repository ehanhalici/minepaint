#!/usr/bin/env bash
# Kullanim: compile.sh -r|-d [gl|cpu|musl] [x11|wayland] [-march=<islemci>]   (-r: Release, -d: Debug)
#   gl    OpenGL arka ucu (varsayilan)          -> build/
#   cpu   libGL'siz, cizim CPU'da               -> build-cpu/
#   musl  cpu arka ucu, musl'e statik tek ikili -> build-musl/ (ortami musl.nix; nix-shell'i betik acar)
#   x11      pencere ve girdi Xlib + XInput2 ile (varsayilan)
#   wayland  pencere ve girdi dogrudan Wayland protokoluyle (kutuphanesiz) -> dizin adina -wayland eklenir
#   -march=<islemci>  clang islemci adi (varsayilan native: derleyen makine); baska makineye verilecek ikili icin or.
#                     -march=x86-64-v3 (taban). Her arka uc ve her derleme turu icin gecerlidir.
# Once statik tip denetimi (verify.sh --no-build), sonra build, sonra calistirma.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"

usage() {
  echo "Usage: compile.sh -r|-d [gl|cpu|musl] [x11|wayland] [-march=<islemci>]" >&2
  echo "  -r: Release build" >&2
  echo "  -d: Debug build" >&2
  echo "  gl (varsayilan): OpenGL; cpu: libGL'siz; musl: cpu + statik tek ikili" >&2
  echo "  x11 (varsayilan) ya da wayland: pencere sistemi" >&2
  echo "  -march=<islemci>: clang islemci adi (varsayilan native; or. x86-64-v3, znver4)" >&2
  exit 1
}

case "${1:-}" in
  -r) BUILD_TYPE=Release ;;
  -d) BUILD_TYPE=Debug ;;
  *) usage ;;
esac
shift
TARGET="" WINDOW="" MARCH=native
for arg in "$@"; do
  case "$arg" in
    -march=?*) MARCH="${arg#-march=}" ;;
    gl|cpu|musl) [ -z "$TARGET" ] || usage; TARGET="$arg" ;;
    x11|wayland) [ -z "$WINDOW" ] || usage; WINDOW="$arg" ;;
    *) usage ;;
  esac
done
case "${TARGET:-gl}" in
  gl) DIR=build; OPTS=(-DMINEPAINT_BACKEND=gl) ;;
  cpu) DIR=build-cpu; OPTS=(-DMINEPAINT_BACKEND=cpu) ;;
  musl) DIR=build-musl; OPTS=(-DMINEPAINT_BACKEND=cpu -DMINEPAINT_MUSL=ON) ;;
esac
OPTS+=("-DMINEPAINT_WINDOW=${WINDOW:-x11}")
[ "${WINDOW:-x11}" = x11 ] || DIR="$DIR-$WINDOW"
# Yanlis ad uzun denetimden once durur; T008 (yigin siniri) derlenen islemciyle olculur.
clang "-march=$MARCH" -dM -E -x c /dev/null > /dev/null || { echo "HATA: -march=$MARCH clang'da yok" >&2; exit 1; }
export MINEPAINT_MARCH="$MARCH"
OPTS+=("-DMINEPAINT_MARCH=$MARCH")

bash "$ROOT/scripts/verify.sh" --no-build
BUILD=(cmake -S "$ROOT" -B "$ROOT/$DIR" -DCMAKE_BUILD_TYPE="$BUILD_TYPE" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "${OPTS[@]}")
if [ "${TARGET:-gl}" = musl ]; then
  nix-shell --pure "$ROOT/musl.nix" --argstr window "${WINDOW:-x11}" --run "$(printf '%q ' "${BUILD[@]}") && cmake --build $(printf '%q' "$ROOT/$DIR")"
else
  "${BUILD[@]}"
  cmake --build "$ROOT/$DIR"
fi
cd "$ROOT/$DIR"
./minepaint
