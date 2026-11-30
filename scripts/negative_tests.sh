#!/usr/bin/env bash
# G27 negatif testler.
#  1) tests/negative/*.dats: her dosya `patsopt -tc` tarafindan REDDEDILMELI ve dosyanin
#     `// beklenen: <egrep-regex>` satirindaki tani ciktida gorunmeli (baska nedenle dusen derleme gecmez).
#  2) tests/runtime/*.dats: CMake ile ayni bayraklarla derlenir (cprelude.h -include, checked_int.cats
#     _ATS_CCOMP_PRELUDE_USER_), calistirilir; surec sifirdan farkli kodla bitmeli ve stderr
#     `// beklenen: <egrep-regex>` satirini icermeli. clang yoksa bu bolum atlanir (yazilir).
# Kullanim: scripts/negative_tests.sh   (nix-shell icinde; PATSHOME gerekir)
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

total=0
fail=0

expected_of() {
  sed -n 's|^// beklenen: ||p' "$1" | head -n 1
}

for f in tests/negative/*.dats; do
  [ -e "$f" ] || continue
  total=$((total + 1))
  want="$(expected_of "$f")"
  if [ -z "$want" ]; then
    fail=$((fail + 1)); echo "FAIL $f: '// beklenen:' satiri yok"; continue
  fi
  if patsopt -tc "${INCLUDES[@]}" -d "$f" > "$WORK/out" 2>&1; then
    fail=$((fail + 1)); echo "FAIL $f: tip denetiminden GECTI (reddedilmeliydi)"; continue
  fi
  if ! grep -Eq "$want" "$WORK/out"; then
    fail=$((fail + 1)); echo "FAIL $f: reddedildi ama beklenen tani yok ($want)"; head -n 15 "$WORK/out"; continue
  fi
  echo "ok   $f (reddedildi: $want)"
done

if command -v clang > /dev/null 2>&1; then
  CFLAGS=(-std=gnu99 -O0 -w -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
          -include src/sys/cprelude.h -DGL_GLEXT_PROTOTYPES -DATS_MEMALLOC_LIBC
          '-D_ATS_CCOMP_PRELUDE_USER_="sys/checked_int.cats"')
  for f in tests/runtime/*.dats; do
    [ -e "$f" ] || continue
    total=$((total + 1))
    base="$(basename "$f" .dats)"
    want="$(expected_of "$f")"
    if ! patsopt "${INCLUDES[@]}" -o "$WORK/${base}_dats.c" -d "$f" > "$WORK/out" 2>&1; then
      fail=$((fail + 1)); echo "FAIL $f: patsopt"; head -n 15 "$WORK/out"; continue
    fi
    if ! clang "${CFLAGS[@]}" -o "$WORK/$base" "$WORK/${base}_dats.c" -lm > "$WORK/out" 2>&1; then
      fail=$((fail + 1)); echo "FAIL $f: clang"; head -n 15 "$WORK/out"; continue
    fi
    "$WORK/$base" > "$WORK/stdout" 2> "$WORK/stderr"
    rc=$?
    if [ "$rc" -eq 0 ]; then
      fail=$((fail + 1)); echo "FAIL $f: surec durmadi (rc=0)"; continue
    fi
    if ! grep -Eq "$want" "$WORK/stderr"; then
      fail=$((fail + 1)); echo "FAIL $f: rc=$rc ama beklenen satir yok ($want)"; head -n 5 "$WORK/stderr"; continue
    fi
    echo "ok   $f (rc=$rc: $(head -n 1 "$WORK/stderr"))"
  done
else
  echo "not: clang yok, tests/runtime atlandi"
fi

echo "negative_tests: total=$total fail=$fail"
[ "$fail" -eq 0 ]
