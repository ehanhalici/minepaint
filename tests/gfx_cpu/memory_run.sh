#!/usr/bin/env bash
# Kosarken istenen bellek (sys/mem_io.sats): gercek canvas + firca motoru + CPU deposu, calloc hata enjeksiyonuyla
# (cam_main.c; ASan + UBSan + LSan). X11 ve pencere kabugu BAGLANMAZ.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/gfx_cpu/memory_run.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
export MINEPAINT_BACKEND=cpu
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_IATS, MP_SYSFLAGS, MP_ASAN_FLAGS, MP_ASAN_ENV
[ -n "${PATSHOME:-}" ] || { echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2; exit 1; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-memory.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
BASE=(-std=gnu99 -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" "${MP_SYSFLAGS[@]}")
SAN=("${MP_ASAN_FLAGS[@]}" -fsanitize=undefined -fno-sanitize-recover=undefined)
UNITS=(src/canvas/*.dats src/draw_engine/*.dats src/brushes/*.dats
       src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats tests/gfx_cpu/cam_glue.dats)
for d in src/gfx_cpu/*.dats; do [ "$d" = src/surf_cpu_x11/surf_cpu_x11.dats ] || UNITS+=("$d"); done
one() {
  local d="$1" b="$2"
  patsopt "${MP_IATS[@]}" -o "$WORK/$b.c" -d "$d" > "$WORK/$b.out" 2>&1 \
    && clang "${BASE[@]}" -w -O1 -g "${SAN[@]}" -c -o "$WORK/$b.o" "$WORK/$b.c" >> "$WORK/$b.out" 2>&1 \
    || { echo "FAIL $d"; head -n 15 "$WORK/$b.out"; return; }
  # Dynload adlari mutlak yoldan turetilir; ATS_DYNLOADFLAG 0 olmayan birimler surucude baslatilir.
  grep -q '^#define ATS_DYNLOADFLAG 0' "$d" || grep -o '^[A-Za-z0-9_]*__dynload()' "$WORK/$b.c" | head -n 1 | sed 's/()$//; s/.*/DL(&)/' > "$WORK/$b.dl"
}
OS=()
for d in "${UNITS[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "${MP_TEST_JOBS:-8}" ]; do wait -n; done
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  one "$d" "$b" &
  OS+=("$WORK/$b.o")
done
wait
cat "$WORK"/*.dl > "$WORK/cam_dl.h" 2> /dev/null
if ! clang "${BASE[@]}" -Wall -Wextra -Wshadow -pedantic -Werror -I "$WORK" -O1 -g "${SAN[@]}" -Wl,--wrap=calloc -o "$WORK/cam" \
     tests/gfx_cpu/cam_main.c "${OS[@]}" -lm > "$WORK/out" 2>&1; then
  echo "FAIL baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20; exit 1
fi
env "${MP_ASAN_ENV[@]}" "$WORK/cam" 2> "$WORK/err"
rc=$?
head -n 40 "$WORK/err"
[ "$rc" -eq 0 ] && tail -n 1 "$WORK/err" | grep -Eq '^gfx_cpu_camera: total=[0-9]+ fail=0$' && exit 0
echo "FAIL tests/gfx_cpu/memory_run.sh (rc=$rc)"
exit 1
