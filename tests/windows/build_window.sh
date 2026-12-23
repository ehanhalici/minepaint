#!/usr/bin/env bash
# tests/windows/window_main.c + gercek src/win_win32 birimleri -> CIKTI (Windows x86-64 .exe, konsol). Yuzey ve isletim sistemi
# birimleri gerekmez. Kullanim (nix-shell windows.nix icinde): bash tests/windows/build_window.sh CIKTI.exe
set -eu
OUT="$1"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
export MINEPAINT_BACKEND=cpu MINEPAINT_WINDOW=win32 MINEPAINT_OS=win
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"
[ -n "${PATSHOME:-}" ] && [ -n "${MINEPAINT_WINCC:-}" ] || { echo "HATA: nix-shell windows.nix icinde calistirin" >&2; exit 1; }
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-win32w.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
CFLAGS=("${MP_SYSFLAGS[@]}" -std=gnu99 -O1 -I src -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" -I "$WORK")
OBJS=()
: > "$WORK/dl.h"
for d in src/win_win32/*.dats src/window/input.dats src/win/win_event_pure.dats src/ui/ui_scale.dats src/sys/{libc,ret,text_io,nzfloat,fmath}.dats tests/win_win32/driver.dats; do
  o="$WORK/$(basename "$d" .dats)"
  patsopt "${MP_IATS[@]}" -o "$o.c" -d "$d" > "$o.out" 2>&1 || { cat "$o.out"; exit 1; }
  "$MP_CC" "${CFLAGS[@]}" -w -c -o "$o.o" "$o.c"
  OBJS+=("$o.o")
  grep -q '^#define ATS_DYNLOADFLAG 0' "$d" || grep -o '^[A-Za-z0-9_]*__dynload()' "$o.c" | head -n 1 | sed 's/()$//; s/.*/DL(&)/' >> "$WORK/dl.h"
done
for c in window_main emit; do "$MP_CC" "${CFLAGS[@]}" -Wall -Wextra -c -o "$WORK/$c.o" "tests/windows/$c.c"; OBJS+=("$WORK/$c.o"); done
"$MINEPAINT_DLLTOOL" -m i386:x86-64 -d cmake/windows_chkstk.def -l "$WORK/libchkstk.a"
"$MP_CC" --target=x86_64-w64-mingw32 -nostdlib -fuse-ld=lld -Wl,--subsystem,console "$MINEPAINT_MINGW_LIB/crt2.o" -o "$OUT" "${OBJS[@]}" \
  -L"$MINEPAINT_MINGW_LIB" -lmingw32 -lmingwex -lucrt "$WORK/libchkstk.a" -lkernel32 -luser32 -lgdi32
