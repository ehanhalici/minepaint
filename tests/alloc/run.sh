#!/usr/bin/env bash
# G25 ayirici testleri: tests/alloc/*.dats, uygulama ile AYNI ayirici ve bayraklarla derlenir
# (ATS_MEMALLOC_USER, cmake/c_sysflags.txt + cprelude.h -include, src/sys/memalloc.c) ve ayrica
# -DMINEPAINT_MEMALLOC_TEST_HOOKS (MINEPAINT_ALLOC_FAIL_AT kancasi; uygulamada yoktur).
# Her test sys/libc.dats + sys/effect_root.dats ile baglanir (heap_new/heap_free, mem_io, env_open/env_close).
# Dosya basi yonergeler:
#   // beklenen-rc: N      (cikis kodu; `!0` = sifirdan farkli)
#   // beklenen: <regex>   (stderr'de aranir; grep -Pzo, cok satirli)
#   // ortam: K=V ...      (istege bagli; teste verilen ortam)
# ALLOC_TEST_SANITIZE: ek derleme/baglama bayraklari (CMake alloc_tests hedefi MINEPAINT_SANITIZERS /
# MINEPAINT_UBSAN'dan doldurur). Kullanim: tests/alloc/run.sh  (nix-shell icinde; PATSHOME gerekir)
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS: cmake/c_sysflags.txt (tek liste)

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
# shellcheck disable=SC2206
SAN=(${ALLOC_TEST_SANITIZE:-})
CFLAGS=(-std=gnu99 -O0 -g -w -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}" -include src/sys/cprelude.h -DATS_MEMALLOC_USER -DMINEPAINT_MEMALLOC_TEST_HOOKS
        "${SAN[@]}")
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

total=0
fail=0

directive() { sed -n "s|^// $2: ||p" "$1" | head -n 1; }

# Ortak birimler (bir kez): sys/libc.dats, sys/effect_root.dats, sys/nzfloat.dats, sys/memalloc.c.
COMMON=()
for d in src/sys/libc.dats src/sys/effect_root.dats src/sys/nzfloat.dats; do
  b="$(basename "$d" .dats)"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  COMMON+=("$WORK/${b}_dats.c")
done
# G30: elle yazilmis C (memalloc.c, test kancalariyla) -Werror ile ayri derlenir; uretilen C -w ile kalir.
CFLAGS_HAND=()
for x in "${CFLAGS[@]}"; do [ "$x" = "-w" ] || CFLAGS_HAND+=("$x"); done
if ! clang "${CFLAGS_HAND[@]}" -Wall -Wextra -Wshadow -pedantic -Werror -Wconversion -Wsign-conversion -Wfloat-conversion -c -o "$WORK/memalloc.o" src/sys/memalloc.c > "$WORK/out" 2>&1; then
  echo "FAIL src/sys/memalloc.c: clang -Werror"; head -n 15 "$WORK/out"; exit 1
fi
COMMON+=("$WORK/memalloc.o")

for f in tests/alloc/*.dats; do
  [ -e "$f" ] || continue
  total=$((total + 1))
  base="$(basename "$f" .dats)"
  want="$(directive "$f" beklenen)"
  want_rc="$(directive "$f" beklenen-rc)"
  env_kv="$(directive "$f" ortam)"
  if [ -z "$want" ] || [ -z "$want_rc" ]; then
    fail=$((fail + 1)); echo "FAIL $f: '// beklenen:' / '// beklenen-rc:' satiri yok"; continue
  fi
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${base}_dats.c" -d "$f" > "$WORK/out" 2>&1; then
    fail=$((fail + 1)); echo "FAIL $f: patsopt"; head -n 15 "$WORK/out"; continue
  fi
  if ! clang "${CFLAGS[@]}" -o "$WORK/$base" "$WORK/${base}_dats.c" "${COMMON[@]}" -lm > "$WORK/out" 2>&1; then
    fail=$((fail + 1)); echo "FAIL $f: clang"; head -n 15 "$WORK/out"; continue
  fi
  # shellcheck disable=SC2086
  env -u MINEPAINT_MEMCHECK -u MINEPAINT_ALLOC_FAIL_AT $env_kv "$WORK/$base" > "$WORK/stdout" 2> "$WORK/stderr"
  rc=$?
  if [ "$want_rc" = "!0" ]; then
    [ "$rc" -ne 0 ] || { fail=$((fail + 1)); echo "FAIL $f: rc=0 (durmaliydi)"; head -n 5 "$WORK/stderr"; continue; }
  elif [ "$rc" -ne "$want_rc" ]; then
    fail=$((fail + 1)); echo "FAIL $f: rc=$rc (beklenen $want_rc)"; head -n 5 "$WORK/stderr"; continue
  fi
  if ! grep -Pzq -- "$want" "$WORK/stderr"; then
    fail=$((fail + 1)); echo "FAIL $f: rc=$rc ama beklenen satir yok ($want)"; head -n 5 "$WORK/stderr"; continue
  fi
  echo "ok   $f (rc=$rc: $(tail -n 1 "$WORK/stderr"))"
done

echo "alloc_tests: total=$total fail=$fail"
[ "$fail" -eq 0 ]
