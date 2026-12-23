#!/usr/bin/env bash
# CPU arka ucunun saf cekirdeklerinin testi (src/gfx_cpu/*_pure): dab, karisim, geri al (cpu_main.c), kare muhasebesi,
# birlestirici ve tarayici (scene_main.c; ikisi de ASan + UBSan + LSan) ve deg_cos_sin'in, agirlik
# toplaminin ve ikili aramanin tam sayimi (rot_main.c, exact_main.c; -O2, 16 is parcacigi). GL, X11 ve kabuk BAGLANMAZ.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/gfx_cpu/run.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
export MINEPAINT_BACKEND=cpu
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_IATS, MP_SYSFLAGS, MP_ASAN_FLAGS, MP_ASAN_ENV
[ -n "${PATSHOME:-}" ] || { echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2; exit 1; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-gfx-cpu.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
BASE=(-std=gnu99 -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" "${MP_SYSFLAGS[@]}")
SAN=("${MP_ASAN_FLAGS[@]}" -fsanitize=undefined -fno-sanitize-recover=undefined)
UNITS=(src/gfx_cpu/dab_kern_pure.dats src/gfx_cpu/blend_pure.dats src/gfx_cpu/patch_kern_pure.dats src/gfx_cpu/rot_pure.dats
       src/canvas/dab_pure.dats src/canvas/tile_pure.dats src/canvas/history_pure.dats src/canvas/mark_pure.dats src/sys/nzfloat.dats src/sys/fmath.dats
       src/canvas/view_pure.dats src/gfx_cpu/frame_pure.dats src/gfx_cpu/raster_pure.dats src/gfx_cpu/edge_pure.dats src/gfx_cpu/scene_pure.dats
       src/gfx_cpu/spare_pure.dats src/gfx_cpu/surf_pure.dats
       src/gfx_cpu/cpu_store.dats tests/gfx_cpu/cpu_glue.dats tests/gfx_cpu/scene_glue.dats)
# Butun birimler iki surucuye de baglanir; surucunun kullanmadigi sarmalayicinin geri cagrisi bostur.
echo 'void scnc_send(int a, int b, int c, int d); void scnc_send(int a, int b, int c, int d) { (void)a; (void)b; (void)c; (void)d; }' > "$WORK/s1.c"
echo 'void gcpu_blocks(int a, int b, int c, int d, int e); void gcpu_blocks(int a, int b, int c, int d, int e) { (void)a; (void)b; (void)c; (void)d; (void)e; }' > "$WORK/s2.c"
OS=() OR=()
for d in "${UNITS[@]}"; do
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  ( patsopt "${MP_IATS[@]}" -o "$WORK/$b.c" -d "$d" > "$WORK/$b.out" 2>&1 \
      && clang "${BASE[@]}" -w -O1 -g "${SAN[@]}" -c -o "$WORK/$b.san.o" "$WORK/$b.c" >> "$WORK/$b.out" 2>&1 \
      && clang "${BASE[@]}" -w -O2 -c -o "$WORK/$b.o" "$WORK/$b.c" >> "$WORK/$b.out" 2>&1 \
      || { echo "FAIL $d"; head -n 15 "$WORK/$b.out"; } ) &
  OS+=("$WORK/$b.san.o"); OR+=("$WORK/$b.o")
done
wait
WARN=(-Wall -Wextra -Wshadow -pedantic -Werror)
if ! clang "${BASE[@]}" "${WARN[@]}" -O2 -g "${SAN[@]}" -o "$WORK/cpu_test" tests/gfx_cpu/cpu_main.c "$WORK/s1.c" "${OS[@]}" -lm > "$WORK/out" 2>&1 \
   || ! clang "${BASE[@]}" "${WARN[@]}" -O2 -g "${SAN[@]}" -Wl,--wrap=calloc -o "$WORK/scene_test" tests/gfx_cpu/scene_main.c "$WORK/s2.c" "${OS[@]}" -lm >> "$WORK/out" 2>&1 \
   || ! clang "${BASE[@]}" "${WARN[@]}" -O2 -o "$WORK/rot_test" tests/gfx_cpu/rot_main.c "$WORK/s1.c" "${OR[@]}" -lm -lpthread >> "$WORK/out" 2>&1; then
  echo "FAIL baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20; exit 1
fi
# Tam sayim surucusu yerel islevleri cagirir: uretilen C ayni ceviri birimindedir (uyarilar uretilen koddan gelir, -w).
mkdir -p "$WORK/x"
for u in frame_pure edge_pure; do cp "$WORK/gfx_cpu_$u.c" "$WORK/x/gfx_cpu_${u}_dats.c"; done
if ! python3 tests/proofs/gen_names.py "$WORK/x" "$ROOT" src/gfx_cpu/frame_pure.dats src/gfx_cpu/edge_pure.dats > "$WORK/out" 2>&1; then
  echo "FAIL ad tablosu (tests/proofs/gen_names.py)"; head -n 15 "$WORK/out"; exit 1
fi
OX=()
for o in "${OR[@]}"; do case "$o" in *gfx_cpu_frame_pure.o|*gfx_cpu_raster_pure.o|*gfx_cpu_edge_pure.o|*glue*|*scene*|*cpu_store*|*spare*|*surf*) ;; *) OX+=("$o") ;; esac; done

fail=0
exact() {
  clang "${BASE[@]}" -w -O2 -I "$WORK/x" -D "MP_UNIT_$2" -o "$WORK/x/$1" tests/gfx_cpu/exact_main.c "${OX[@]}" ${3:-} -lm -lpthread > "$WORK/x/$1.out" 2>&1 \
    || { grep -E "error|undefined" "$WORK/x/$1.out" | head -n 10; return 1; }
  "$WORK/x/$1"
}
exact frame FRAME 2> "$WORK/x/frame.err" &
p4=$!
exact edge EDGE 2> "$WORK/x/edge.err" &
p5=$!
env "${MP_ASAN_ENV[@]}" "$WORK/cpu_test" 2> "$WORK/cpu.err" &
p1=$!
env "${MP_ASAN_ENV[@]}" "$WORK/scene_test" 2> "$WORK/scene.err" &
p3=$!
"$WORK/rot_test" 2> "$WORK/rot.err" &
p2=$!
wait $p1 || fail=1
wait $p2 || fail=1
wait $p3 || fail=1
wait $p4 || fail=1
wait $p5 || fail=1
cat "$WORK/x/frame.err" "$WORK/x/edge.err"
head -n 30 "$WORK/cpu.err"; cat "$WORK/rot.err"; head -n 30 "$WORK/scene.err"
tail -n 1 "$WORK/scene.err" | grep -Eq '^gfx_cpu_scene: total=[0-9]+ fail=0$' || fail=1
tail -n 1 "$WORK/cpu.err" | grep -Eq '^gfx_cpu_tests: total=[0-9]+ fail=0$' || fail=1
grep -Eq '^gfx_cpu_exact_frame: inputs=16842752 fail=0$' "$WORK/x/frame.err" || fail=1
grep -Eq '^gfx_cpu_exact_dirty: inputs=[0-9]+ fail=0$' "$WORK/x/frame.err" || fail=1
grep -Eq '^gfx_cpu_exact_edge: inputs=65566721 fail=0$' "$WORK/x/edge.err" || fail=1
grep -Eq '^gfx_cpu_rot: inputs=[0-9]+ fail=0 ' "$WORK/rot.err" || fail=1
[ "$fail" -eq 0 ] || echo "FAIL tests/gfx_cpu"
[ "$fail" -eq 0 ]
