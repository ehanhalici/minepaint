#!/usr/bin/env bash
# XI2 kalem yolu kosum takimi (X sunucusu ve donanim GEREKMEZ; her zaman kosar).
#
# GERCEK src/x11/xi2.dats + src/x11/xi2_pure.dats + src/x11/xi2_axis.dats + src/x11/xlib_copy.dats + src/window/input.dats
# (ve sys/libc, effect_root, airlock, text_io) uygulamanin bayraklariyla derlenir; XI2 icin elle yazilmis C
# yoktur (Xlib/XI2 ATS'ten dogrudan baglanir). libX11/libXi BAGLANMAZ: ATS'in cagirdigi X/XI2 islevleri (XIQueryDevice,
# XGetEventData, ...) tests/x11/xi2_harness.c'de sahte tablolarla tanimlidir (baglama zamani ikamesi). Ayrinti: o
# dosyanin basi.
#
# Kullanim (nix-shell icinde; PATSHOME gerekir):
#   bash scripts/xi2_tests.sh            normal derleme (uygulamanin -O0 -g bayraklari)
#   bash scripts/xi2_tests.sh --san      ASan + LeakSanitizer + UBSan (-fno-sanitize-recover=all; CMake MINEPAINT_SANITIZERS ile ayni):
#                                        surec sonunda sizinti bulunursa kosum BASARISIZ (eski canli-blok iddialarinin yerini tutar)
#   XI2_TEST_SANITIZE="..." ya da RUNTIME_TEST_SANITIZE="..." ek derleme/baglama bayraklari (CMake xi2_tests hedefi).
# clang yoksa ATLANIR (acik mesaj, cikis 0). Sanitizer tanisi her kipte hatadir.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS: cmake/c_sysflags.txt (tek liste)

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi
if ! command -v clang > /dev/null 2>&1; then
  echo "xi2_tests: ATLANDI: clang PATH'te yok"
  exit 0
fi

SAN_FLAGS="${XI2_TEST_SANITIZE:-${RUNTIME_TEST_SANITIZE:-}}"
if [ "${1:-}" = "--san" ]; then
  SAN_FLAGS="-fsanitize=address,undefined -fno-sanitize=function -fno-sanitize-recover=all -fno-omit-frame-pointer"
fi
# shellcheck disable=SC2206
SAN=($SAN_FLAGS)

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O0 -g
        -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}"
        "${SAN[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-xi2.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

UNITS=(src/x11/xi2.dats src/x11/xi2_pure.dats src/x11/xi2_axis.dats src/x11/xlib_copy.dats src/window/input.dats
       src/sys/ascii_ci.dats src/sys/libc.dats src/sys/ret.dats src/sys/effect_root.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats)
CS=()
for d in "${UNITS[@]}"; do
  b="$(basename "$d" .dats)"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  CS+=("$WORK/${b}_dats.c")
done

# Dynload adlari mutlak yoldan turetilir (patsopt); uretilen C'den okunur.
dl_of() { grep -o '[A-Za-z0-9_]*__dynload\b' "$1" | head -n 1 | sed 's/_dynload$//'; }
DL_XI2="$(dl_of "$WORK/xi2_dats.c")"
DL_INPUT="$(dl_of "$WORK/input_dats.c")"
if [ -z "$DL_XI2" ] || [ -z "$DL_INPUT" ]; then
  echo "FAIL dynload adlari bulunamadi"; exit 1
fi

# Uretilen ATS C'si uygulamadaki gibi uyari verir; uyarilar yalniz kosum dosyasinda hatadir.
if ! clang "${CFLAGS[@]}" -Werror -c -o "$WORK/harness.o" tests/x11/xi2_harness.c \
     "-DXI2_DL_XI2=$DL_XI2" "-DXI2_DL_INPUT=$DL_INPUT" > "$WORK/out" 2>&1; then
  echo "FAIL tests/x11/xi2_harness.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
# xlib_copy birimi (TEK memcpy baglamasi) ayri derlenir: memcpy -> xi2_test_memcpy (kosum dosyasinda; gercek kopya,
# senaryo (u) icin secilen boyutta hedef disi donus). Derleyicinin yerlesik memcpy'si donusu hedef sayar: CopyOdd yolu
# (xi2_scan / xi2_raw_event unexpected_return) yalniz bu adla sinanabilir. Diger birimler degismez.
XC_C=""
for c in "${CS[@]}"; do case "$c" in */xlib_copy_dats.c) XC_C="$c" ;; esac; done
if [ -z "$XC_C" ] || ! clang "${CFLAGS[@]}" -w -Dmemcpy=xi2_test_memcpy -c -o "$WORK/xlib_copy.o" "$XC_C" \
     > "$WORK/out" 2>&1; then
  echo "FAIL xlib_copy_dats.c: clang (-Dmemcpy=xi2_test_memcpy)"; head -n 20 "$WORK/out"; exit 1
fi
CS_LINK=()
for c in "${CS[@]}"; do [ "$c" = "$XC_C" ] || CS_LINK+=("$c"); done
# -lX11/-lXi YOK: tanimsiz X simgesi baglamada hata verir (sahte tam olmali). -lm surucunun kendi libm cagrisi icindir.
if ! clang "${CFLAGS[@]}" -w -o "$WORK/xi2_harness" "$WORK/harness.o" "$WORK/xlib_copy.o" "${CS_LINK[@]}" -lm \
     > "$WORK/out" 2>&1; then
  echo "FAIL baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20; exit 1
fi

echo "xi2_tests: sanitizer=${SAN_FLAGS:-yok}"
env "${MP_ASAN_ENV[@]}" \
  "$WORK/xi2_harness" > "$WORK/stdout" 2> "$WORK/stderr"
rc=$?
cat "$WORK/stdout"
fail=0
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL kosum rc=$rc"; fi
if grep -Eq "runtime error:|AddressSanitizer|LeakSanitizer" "$WORK/stderr"; then
  fail=1; echo "FAIL sanitizer tanisi:"; grep -E -A6 "runtime error:|Sanitizer" "$WORK/stderr" | head -n 30
fi
# Yakalanmamis stderr (senaryo disi log) olmamali: kosum (m) oncesi tazeleme retleri disinda.
extra="$(grep -v -E '"event":"xi2_(device|device_classes|pressure_axis)","status":"rejected"' "$WORK/stderr" | grep -c .)"
if [ "$extra" -ne 0 ]; then fail=1; echo "FAIL beklenmeyen stderr satirlari:"; head -n 10 "$WORK/stderr"; fi
if [ "$fail" -eq 0 ]; then echo "xi2_tests: OK"; fi
[ "$fail" -eq 0 ]
