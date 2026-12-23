#!/usr/bin/env bash
# Kullanim: compile.sh -r|-d [gl|cpu|musl]   (-r: Release, -d: Debug)
#   gl    OpenGL arka ucu (varsayilan)          -> build/
#   cpu   libGL'siz, cizim CPU'da               -> build-cpu/
#   musl  cpu arka ucu, musl'e statik tek ikili -> build-musl/ (ortami musl.nix; nix-shell'i betik acar)
# Once statik tip denetimi (verify.sh --no-build), sonra build, sonra calistirma.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"

usage() {
  echo "Usage: compile.sh -r|-d [gl|cpu|musl]" >&2
  echo "  -r: Release build" >&2
  echo "  -d: Debug build" >&2
  echo "  gl (varsayilan): OpenGL; cpu: libGL'siz; musl: cpu + statik tek ikili" >&2
  exit 1
}

case "${1:-}" in
  -r) BUILD_TYPE=Release ;;
  -d) BUILD_TYPE=Debug ;;
  *) usage ;;
esac
case "${2:-gl}" in
  gl) DIR=build; OPTS=(-DMINEPAINT_BACKEND=gl) ;;
  cpu) DIR=build-cpu; OPTS=(-DMINEPAINT_BACKEND=cpu) ;;
  musl) DIR=build-musl; OPTS=(-DMINEPAINT_BACKEND=cpu -DMINEPAINT_MUSL=ON) ;;
  *) usage ;;
esac

bash "$ROOT/scripts/verify.sh" --no-build
BUILD=(cmake -S "$ROOT" -B "$ROOT/$DIR" -DCMAKE_BUILD_TYPE="$BUILD_TYPE" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "${OPTS[@]}")
if [ "$DIR" = build-musl ]; then
  nix-shell --pure "$ROOT/musl.nix" --run "$(printf '%q ' "${BUILD[@]}") && cmake --build $(printf '%q' "$ROOT/$DIR")"
else
  "${BUILD[@]}"
  cmake --build "$ROOT/$DIR"
fi
cd "$ROOT/$DIR"
./minepaint
