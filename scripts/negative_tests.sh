#!/usr/bin/env bash
# G27 negatif testler.
#  1) tests/negative/*.dats: her dosya `patsopt -tc` tarafindan REDDEDILMELI ve dosyanin
#     `// beklenen: <egrep-regex>` satirindaki tani ciktida gorunmeli (baska nedenle dusen derleme gecmez).
#  2) tests/runtime/*.dats: UYGULAMA ile AYNI ayirici ve bayraklarla derlenir (G25: ATS_MEMALLOC_USER +
#     src/sys/memalloc.c; -std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O0 -g; cmake/c_sysflags.txt
#     + cprelude.h -include) ve sys/libc.dats, sys/effect_root.dats,
#     sys/text_io.dats, sys/nzfloat.dats ile baglanir. MINEPAINT_MEMALLOC_TEST_HOOKS YOKTUR (o yalniz tests/alloc).
#     Dosya basi yonergeler:
#       // beklenen: <egrep-regex>     stderr'de aranir (zorunlu)
#       // beklenen-rc: N | !0         cikis kodu (varsayilan `!0`: sifirdan farkli)
#       // ortam: K=V ...              teste verilen ek ortam
#       // gecici-dizin: evet          MP_TEST_DIR=<bos, yazilabilir gecici dizin>; icinde `ro/` (0555) hazirdir
#       // kok-ise-atla: evet          root olarak kosuluyorsa (izinler etkisiz) test ATLANIR (yazilir, hata degil)
#       // baglama-reddi: evet         birim BAGLANAMAMALI (G03 ikinci assume'un ATSassume cift tanimi; yalniz
#                                      tests/link_fixtures). `beklenen` derleyici/baglayici ciktisinda aranir, ikili
#                                      kosulmaz. (Eski int/float baglama-reddi testleri T003/T004 fiksturlerine tasindi:
#                                      tests/tailcall_fixtures/intop_unproved_*.dats, scripts/check_tailcall.py --selftest)
#  3) tests/link_fixtures/*.dats: ayni kurallarla (2. bolum); bilerek ihlallidir (G03 ikinci assume), check_ast.py
#     bu dizini taramaz.
#     clang yoksa bu bolum atlanir (yazilir).
# RUNTIME_TEST_SANITIZE: ek derleme/baglama bayraklari (CMake `runtime_tests` hedefi MINEPAINT_SANITIZERS /
# MINEPAINT_UBSAN'dan doldurur; ASan+UBSan). Sanitizer tanisi (`runtime error:`, `AddressSanitizer`) her testte
# hatadir, `beklenen` onu ayrica kabul etmiyorsa.
# Kullanim: scripts/negative_tests.sh [--runtime]   (nix-shell icinde; PATSHOME gerekir; --runtime: yalniz 2. bolum)
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS: cmake/c_sysflags.txt (tek liste)

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

ONLY_RUNTIME=0
if [ "${1:-}" = "--runtime" ]; then ONLY_RUNTIME=1; fi

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
WORK="$(mktemp -d)"
# ro/ dizinleri 0555'tir: silmeden once yazma izni geri verilir.
trap 'chmod -R u+w "$WORK" 2> /dev/null; rm -rf "$WORK"' EXIT

total=0
fail=0

directive() { sed -n "s|^// $2: ||p" "$1" | head -n 1; }
expected_of() { directive "$1" beklenen; }

if [ "$ONLY_RUNTIME" -eq 0 ]; then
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
fi

if command -v clang > /dev/null 2>&1; then
  # shellcheck disable=SC2206
  SAN=(${RUNTIME_TEST_SANITIZE:-})
  # CMakeLists.txt: CMAKE_C_FLAGS + CMAKE_C_FLAGS_DEBUG + C99 + minepaint hedef tanimlari.
  CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O0 -g
          -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
          "${MP_SYSFLAGS[@]}" -include src/sys/cprelude.h -DATS_MEMALLOC_USER
          "${SAN[@]}")
  COMMON=()
  common_ok=1
  for d in src/sys/libc.dats src/sys/effect_root.dats src/sys/text_io.dats src/sys/nzfloat.dats; do
    b="$(basename "$d" .dats)"
    if ! patsopt "${INCLUDES[@]}" -o "$WORK/common_${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
      echo "FAIL $d: patsopt (ortak birim)"; head -n 15 "$WORK/out"; common_ok=0; break
    fi
    COMMON+=("$WORK/common_${b}_dats.c")
  done
  # G30: elle yazilmis C (memalloc.c) -Werror ile ayri derlenir.
  if [ "$common_ok" -eq 1 ] && ! clang "${CFLAGS[@]}" -Werror -Wconversion -Wsign-conversion -Wfloat-conversion \
       -c -o "$WORK/memalloc.o" src/sys/memalloc.c > "$WORK/out" 2>&1; then
    echo "FAIL src/sys/memalloc.c: clang -Werror"; head -n 15 "$WORK/out"; common_ok=0
  fi
  COMMON+=("$WORK/memalloc.o")
  is_root=0
  if [ "$(id -u)" = "0" ]; then is_root=1; fi
  for f in tests/runtime/*.dats tests/link_fixtures/*.dats; do
    [ -e "$f" ] || continue
    total=$((total + 1))
    if [ "$common_ok" -ne 1 ]; then fail=$((fail + 1)); echo "FAIL $f: ortak birimler derlenemedi"; continue; fi
    base="$(basename "$f" .dats)"
    want="$(expected_of "$f")"
    want_rc="$(directive "$f" beklenen-rc)"
    [ -n "$want_rc" ] || want_rc='!0'
    env_kv="$(directive "$f" ortam)"
    if [ -z "$want" ]; then
      fail=$((fail + 1)); echo "FAIL $f: '// beklenen:' satiri yok"; continue
    fi
    if [ "$(directive "$f" kok-ise-atla)" = "evet" ] && [ "$is_root" -eq 1 ]; then
      echo "atla $f (root: dizin izinleri etkisiz)"; continue
    fi
    if [ "$(directive "$f" gecici-dizin)" = "evet" ]; then
      tdir="$WORK/$base.d"
      mkdir -p "$tdir/ro" && chmod 0555 "$tdir/ro"
      env_kv="$env_kv MP_TEST_DIR=$tdir"
    fi
    if ! patsopt "${INCLUDES[@]}" -o "$WORK/${base}_dats.c" -d "$f" > "$WORK/out" 2>&1; then
      fail=$((fail + 1)); echo "FAIL $f: patsopt"; head -n 15 "$WORK/out"; continue
    fi
    if [ "$(directive "$f" baglama-reddi)" = "evet" ]; then
      if clang "${CFLAGS[@]}" -o "$WORK/$base" "$WORK/${base}_dats.c" "${COMMON[@]}" -lm > "$WORK/out" 2>&1; then
        fail=$((fail + 1)); echo "FAIL $f: baglandi (baglama reddedilmeliydi)"; continue
      fi
      if ! grep -Eq -- "$want" "$WORK/out"; then
        fail=$((fail + 1)); echo "FAIL $f: baglama reddedildi ama beklenen tani yok ($want)"; head -n 10 "$WORK/out"; continue
      fi
      echo "ok   $f (baglama reddedildi: $(grep -Eo -- "$want" "$WORK/out" | head -n 1))"; continue
    fi
    if ! clang "${CFLAGS[@]}" -o "$WORK/$base" "$WORK/${base}_dats.c" "${COMMON[@]}" -lm > "$WORK/out" 2>&1; then
      fail=$((fail + 1)); echo "FAIL $f: clang"; grep -E "error" "$WORK/out" | head -n 15; continue
    fi
    # shellcheck disable=SC2086
    env -u MINEPAINT_MEMCHECK $env_kv "$WORK/$base" > "$WORK/stdout" 2> "$WORK/stderr"
    rc=$?
    if [ "$want_rc" = "!0" ]; then
      if [ "$rc" -eq 0 ]; then
        fail=$((fail + 1)); echo "FAIL $f: surec durmadi (rc=0)"; head -n 5 "$WORK/stderr"; continue
      fi
    elif [ "$rc" -ne "$want_rc" ]; then
      fail=$((fail + 1)); echo "FAIL $f: rc=$rc (beklenen $want_rc)"; head -n 5 "$WORK/stderr"; continue
    fi
    if ! grep -Eq -- "$want" "$WORK/stderr"; then
      fail=$((fail + 1)); echo "FAIL $f: rc=$rc ama beklenen satir yok ($want)"; head -n 5 "$WORK/stderr"; continue
    fi
    if grep -Eq "runtime error:|AddressSanitizer|LeakSanitizer" "$WORK/stderr" \
       && ! printf '%s' "$want" | grep -q "Sanitizer"; then
      fail=$((fail + 1)); echo "FAIL $f: sanitizer tanisi"; grep -E "runtime error:|Sanitizer" "$WORK/stderr" | head -n 5; continue
    fi
    echo "ok   $f (rc=$rc: $(grep -E -- "$want" "$WORK/stderr" | head -n 1))"
  done
else
  echo "not: clang yok, tests/runtime atlandi"
fi

echo "negative_tests: total=$total fail=$fail"
[ "$fail" -eq 0 ]
