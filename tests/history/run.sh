#!/usr/bin/env bash
# Geri al / yinele defterinin (src/canvas/history_pure.dats) birim testi: bagimsiz C referans modeline karsi.
#
# Saf defter (history_pure.dats) + dab geometrisinin bagimlilari (canvas/dab_pure.dats, canvas/tile_pure.dats, sys/nzfloat.dats, sys/libc.dats)
# + ATS sarmalayicilari (tests/history/hist_glue.dats) uygulama ile ayni bayraklarla ve ASan + UBSan + LeakSanitizer ile
# derlenir ve tests/history/hist_main.c surucusune baglanir. GL, X11, canvas kabugu BAGLANMAZ (-lGL/-lX11 yoktur: defter
# bir etki simgesi isteseydi baglama burada basarisiz olurdu). Surucu 200 bin islemlik deterministik rastgele diziyi,
# hedefli senaryolari (halka sarma, yineleme kesme, havuz tahliyesi, tasma, tek parcalik halka, isaret sayfalari) ve dab blok araligini
# bagimsiz referans modele karsi denetler; son satir (stderr) `history_tests: total=N fail=0` olmalidir.
# HISTORY_TEST_SANITIZE (ya da RUNTIME_TEST_SANITIZE): ek derleme/baglama bayraklari.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/history/run.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS, MP_ASAN_FLAGS, MP_ASAN_ENV

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

# shellcheck disable=SC2206
SAN=("${MP_ASAN_FLAGS[@]}" -fsanitize=undefined -fno-sanitize-recover=undefined ${HISTORY_TEST_SANITIZE:-${RUNTIME_TEST_SANITIZE:-}})
INCLUDES=("${MP_IATS[@]}")   # scripts/cflags.sh
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O1 -g
        -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}"
        "${SAN[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-history.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

UNITS=(src/canvas/history_pure.dats src/canvas/mark_pure.dats src/canvas/dab_pure.dats src/canvas/tile_pure.dats src/sys/nzfloat.dats src/sys/fmath.dats src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats
       tests/history/hist_glue.dats)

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

if ! clang "${CFLAGS[@]}" -Werror -c -o "$WORK/hist_main.o" tests/history/hist_main.c > "$WORK/out" 2>&1; then
  echo "FAIL tests/history/hist_main.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
# -lX11/-lGL YOK: yalniz -lm (surucunun kendi referans modeli libm kullanir; defter birimleri libm istemez).
if ! clang "${CFLAGS[@]}" -w -o "$WORK/hist_test" "$WORK/hist_main.o" "${CS[@]}" -lm > "$WORK/out" 2>&1; then
  echo "FAIL baglama (defter etki simgesi istiyor olabilir)"; grep -E "error|undefined" "$WORK/out" | head -n 20
  exit 1
fi

env "${MP_ASAN_ENV[@]}" "$WORK/hist_test" > "$WORK/stdout" 2> "$WORK/stderr"
rc=$?
summary="$(tail -n 1 "$WORK/stderr")"
fail=0
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL hist_test rc=$rc"; head -n 30 "$WORK/stderr"; fi
if ! echo "$summary" | grep -Eq '^history_tests: total=[0-9]+ fail=0$'; then
  fail=1; echo "FAIL ozet satiri: $summary"
fi
echo "$summary"
[ "$fail" -eq 0 ]
