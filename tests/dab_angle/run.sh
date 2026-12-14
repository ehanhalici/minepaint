#!/usr/bin/env bash
# canvas/dab_pure.dats dab_angle_deg (glRotatef acisi, Dab.angle derece) TAM SAYIM testi: tum 2^32 float girdide uretilen
# GERCEK islev isaretli fmodf(|a|, 360) ile bit bit ayni, NaN / +-inf -> +0, |sonuc| < 360 (ayrinti:
# tests/dab_angle/dab_angle_main.c). CBMC k.dab_angle_deg'in yaninda bu sayim kesinligin dayanagidir
# (tests/proofs/ASSUMPTIONS.md). Birimler (canvas/dab_pure + sys/nzfloat + sys/fmath) uygulama ile ayni sistem
# bayraklariyla (cmake/c_sysflags.txt) -O2 derlenir; yerel islevin adi tests/proofs/gen_names.py ile uretilir
# (patsopt sayaci elle yazilmaz). 16 is parcacigi, birkac saniye. Son satir `dab_angle_tests: total=N fail=0`.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/dab_angle/run.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
CFLAGS=(-std=gnu99 -O2 -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" "${MP_SYSFLAGS[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-dab-angle.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

UNITS=(src/canvas/dab_pure.dats src/sys/nzfloat.dats src/sys/fmath.dats)
for d in "${UNITS[@]}"; do
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
done
if ! python3 tests/proofs/gen_names.py "$WORK" "$ROOT" "${UNITS[@]}" > "$WORK/out" 2>&1; then
  echo "FAIL ad tablosu (tests/proofs/gen_names.py)"; head -n 15 "$WORK/out"; exit 1
fi
# Uretilen C ayni ceviri biriminde (yerel islev static): uyarilar uretilen koddan gelir, -w.
if ! clang "${CFLAGS[@]}" -w -I "$WORK" -o "$WORK/dab_angle_test" tests/dab_angle/dab_angle_main.c \
       "$WORK/sys_nzfloat_dats.c" "$WORK/sys_fmath_dats.c" -lm -lpthread > "$WORK/out" 2>&1; then
  echo "FAIL tests/dab_angle/dab_angle_main.c: clang"; grep -E "error|undefined" "$WORK/out" | head -n 20; exit 1
fi

t_start=$(date +%s)
"$WORK/dab_angle_test" > "$WORK/stdout" 2> "$WORK/stderr"
rc=$?
cat "$WORK/stdout"
summary="$(tail -n 1 "$WORK/stderr")"
fail=0
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL dab_angle_test rc=$rc"; fi
if ! echo "$summary" | grep -Eq '^dab_angle_tests: total=[0-9]+ fail=0$'; then
  fail=1; echo "FAIL ozet satiri: $summary"
fi
echo "$summary (sure $(( $(date +%s) - t_start )) sn)"
[ "$fail" -eq 0 ]
