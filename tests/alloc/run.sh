#!/usr/bin/env bash
# Bellek testleri: tests/alloc/*.dats, uygulama ile AYNI bayraklarla (cmake/c_sysflags.txt: ATS libc ayiricisi,
# -DATS_MEMALLOC_LIBC) ve ASan + LeakSanitizer ile derlenir. src/ altinda elle yazilmis ayirici YOKTUR; sizinti ve
# gecersiz/cift serbest birakma sanitizer'in isidir, her test bunun bir yonunu sinar (sizinti raporlanir, dengeli
# program temiz, cift/gecersiz serbest birakma ASan'da, tasan calloc arac zincirinin libc ayiricisinda durur).
# Her test sys/libc.dats + sys/effect_root.dats ile baglanir (env_open/env_close); ham tahsis testleri ATS libc
# ayiricisina (atsruntime_*_libc) dogrudan baglanir.
# Dosya basi yonergeler:
#   // beklenen-rc: N      (cikis kodu; `!0` = sifirdan farkli)
#   // beklenen: <regex>   (stderr'de aranir; grep -Pzo, cok satirli)
#   // ortam: K=V ...      (istege bagli; teste verilen ortam; ASAN_OPTIONS verilirse varsayilani degistirir)
#   // lsan-bastirma: evet (tests/lsan.supp ACIK kosulur: ATS kodunun sizintisini gizlememeli)
# ALLOC_TEST_SANITIZE: ASan'a ek derleme/baglama bayraklari (CMake alloc_tests hedefi MINEPAINT_SANITIZERS /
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
SAN=("${MP_ASAN_FLAGS[@]}" ${ALLOC_TEST_SANITIZE:-})
CFLAGS=(-std=gnu99 -O0 -g -w -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}"
        "${SAN[@]}")
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

total=0
fail=0

directive() { sed -n "s|^// $2: ||p" "$1" | head -n 1; }

# Ortak birimler (bir kez): sys/libc.dats, sys/effect_root.dats, sys/nzfloat.dats.
COMMON=()
for d in src/sys/libc.dats src/sys/ret.dats src/sys/effect_root.dats src/sys/nzfloat.dats src/sys/fmath.dats; do
  b="$(basename "$d" .dats)"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  COMMON+=("$WORK/${b}_dats.c")
done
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
  if ! clang "${CFLAGS[@]}" -o "$WORK/$base" "$WORK/${base}_dats.c" "${COMMON[@]}" > "$WORK/out" 2>&1; then
    fail=$((fail + 1)); echo "FAIL $f: clang"; head -n 15 "$WORK/out"; continue
  fi
  # shellcheck disable=SC2086
  if [ "$(directive "$f" lsan-bastirma)" = "evet" ]; then SANENV=("${MP_ASAN_ENV_APP[@]}"); else SANENV=("${MP_ASAN_ENV[@]}"); fi
  env "${SANENV[@]}" $env_kv "$WORK/$base" > "$WORK/stdout" 2> "$WORK/stderr"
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

echo "alloc_tests (ASan+LSan): total=$total fail=$fail"
[ "$fail" -eq 0 ]
