#!/usr/bin/env bash
# sys/fmath libm portlarinin testi (ayrinti: tests/fmath/fmath_main.c basligi): fm_fabsf, fm_floorf, fm_expf, fm_sqrtf TUM
# 2^32 girdide; fm_logf alandaki tum girdilerde; fm_hypotf ve fm_fmodf (alaninda) yogun kenar kumesi capraz carpimi + 10^9
# rastgele ciftte host libm (glibc 2.42, x86-64-v3 FMA ifunc kolu) ile bit bit karsilastirilir (NaN yukleri dahil).
#
# sys/fmath.dats + bagimliliklari (sys/nzfloat.dats) + tests/fmath/fmath_glue.dats (C adli sarmalayicilar) uygulama ile
# ayni sistem bayraklariyla (cmake/c_sysflags.txt; -mfma zorunlu) derlenir ve tests/fmath/fmath_main.c surucusune
# baglanir. Surucu libm'i yalniz referans olarak kullanir (tests/ src/ degildir). Host glibc 2.42 / FMA degilse test
# gorunur bicimde BASARISIZ olur. Hiz icin -O2 ve sanitizer'siz derlenir (16 is parcacigi).
# Son satir: `fmath_tests: total=N fail=0`.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/fmath/run.sh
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
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O2 -g
        -I src -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-fmath.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

UNITS=(src/sys/fmath.dats src/sys/nzfloat.dats tests/fmath/fmath_glue.dats)

CS=()
for d in "${UNITS[@]}"; do
  b="$(echo "$d" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
    echo "FAIL $d: ATS_DYNLOADFLAG 0 degil (bu surucu dynload cagirmaz)"; exit 1
  fi
  CS+=("$WORK/${b}_dats.c")
done

if ! clang "${CFLAGS[@]}" -Werror -c -o "$WORK/fmath_main.o" tests/fmath/fmath_main.c > "$WORK/out" 2>&1; then
  echo "FAIL tests/fmath/fmath_main.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
if ! clang "${CFLAGS[@]}" -w -o "$WORK/fmath_test" "$WORK/fmath_main.o" "${CS[@]}" -lm -lpthread > "$WORK/out" 2>&1; then
  echo "FAIL baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20
  exit 1
fi

"$WORK/fmath_test" > "$WORK/stdout" 2> "$WORK/stderr"
rc=$?
cat "$WORK/stdout"
summary="$(tail -n 1 "$WORK/stderr")"
fail=0
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL fmath_test rc=$rc"; fi
if ! echo "$summary" | grep -Eq '^fmath_tests: total=[0-9]+ fail=0$'; then
  fail=1; echo "FAIL ozet satiri: $summary"
fi
echo "$summary"
[ "$fail" -eq 0 ]
