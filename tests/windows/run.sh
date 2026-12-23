#!/usr/bin/env bash
# Win32 pencere arka ucunun Windows'suz sinamalari (tests/windows/win32_harness.c): gercek src/win_win32 birimleri sahte user32 ile
# baglanir, ASan + LeakSanitizer + UBSan altinda kosar. MinGW ortami (nix-shell windows.nix) varsa msg_pure.sats sabitleri gercek
# basliklarla da karsilastirilir.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/windows/run.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
export MINEPAINT_BACKEND=cpu MINEPAINT_WINDOW=win32 MINEPAINT_OS=win
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"
[ -n "${PATSHOME:-}" ] || { echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2; exit 1; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-win32.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
mapfile -t COMMON < <(grep -h -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' cmake/c_sysflags.txt)
SAN=("${MP_ASAN_FLAGS[@]}" -fsanitize=undefined -fno-sanitize=function -fno-sanitize-recover=all)
CFLAGS=(-std=gnu99 -U_FORTIFY_SOURCE -O1 -g -I src -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" "${COMMON[@]}"
        -include tests/windows/fake/windows.h "${SAN[@]}")
fail=0

python3 tests/windows/check_consts.py clang -include tests/windows/fake/windows.h || fail=1
if [ -n "${MINEPAINT_MINGW_INCLUDE:-}" ]; then python3 tests/windows/check_consts.py "$MP_CC" "${MP_SYSFLAGS[@]}" || fail=1
else echo "atla sabitler MinGW ile: windows.nix ortami yok"; fi

UNITS=(src/win_win32/*.dats src/window/input.dats src/win/win_event_pure.dats src/ui/ui_scale.dats
       src/sys/{libc,ret,text_io,nzfloat,fmath}.dats tests/win_win32/driver.dats)
OBJS=()
for d in "${UNITS[@]}"; do
  o="$WORK/$(basename "$d" .dats)"
  { patsopt "${MP_IATS[@]}" -o "$o.c" -d "$d" && clang "${CFLAGS[@]}" -w -c -o "$o.o" "$o.c"; } > "$o.out" 2>&1 \
    || { echo "FAIL $d"; head -n 15 "$o.out"; exit 1; }
  OBJS+=("$o.o")
  grep -q '^#define ATS_DYNLOADFLAG 0' "$d" || grep -o '^[A-Za-z0-9_]*__dynload()' "$o.c" | head -n 1 | sed 's/()$//; s/.*/DL(&)/' >> "$WORK/dl.h"
done
clang "${CFLAGS[@]}" -Wall -Wextra -Wshadow -Werror -I "$WORK" -o "$WORK/harness" tests/windows/win32_harness.c tests/windows/emit.c "${OBJS[@]}" > "$WORK/out" 2>&1 \
  || { echo "FAIL baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20; exit 1; }
env "${MP_ASAN_ENV[@]}" "$WORK/harness" > "$WORK/stdout" 2> "$WORK/stderr"
rc=$?
if [ -n "${VERBOSE:-}" ]; then cat "$WORK/stdout"; else grep -A2 FAIL "$WORK/stdout"; tail -n 1 "$WORK/stdout"; fi
if [ "$rc" -ne 0 ] || [ -s "$WORK/stderr" ]; then fail=1; echo "FAIL kosum rc=$rc"; head -n 30 "$WORK/stderr"; fi
echo "win32_tests: fail=$fail"
exit "$fail"
