#!/usr/bin/env bash
# Wayland saf cekirdeginin testleri (src/win_wl/*_pure): bilesimci gerekmez.
#   pure_test.c    basinc donusumu tam sayimi
#   keymap_test.c  tus haritasi ayristiricisi: xkeyboard-config'teki BUTUN duzenler libxkbcommon ile karsilastirilir; bozuk metin
# Uretilen C uygulama ile ayni sistem bayraklariyla, ASan + UBSan ile derlenir. libxkbcommon ve duzen verisi yalniz testtedir
# (shell.nix; XKB_CONFIG_ROOT). Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/wayland/run.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS, MP_IATS

if [ -z "${PATSHOME:-}" ]; then echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2; exit 1; fi
if ! pkg-config --exists xkbcommon; then echo "HATA: libxkbcommon yok (shell.nix'te; nix-shell icinde calistirin)" >&2; exit 1; fi
LST="${XKB_CONFIG_ROOT:-}/rules/evdev.lst"
if [ ! -r "$LST" ]; then echo "HATA: XKB_CONFIG_ROOT/rules/evdev.lst okunamiyor (shell.nix verir)" >&2; exit 1; fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-wayland.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
CFLAGS=(-std=gnu99 -Wall -Wextra -U_FORTIFY_SOURCE -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined
        -I src -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" "${MP_SYSFLAGS[@]}")
UNITS=(src/win_wl/*_pure.dats src/win/win_event_pure.dats src/ui/ui_scale.dats src/sys/nzfloat.dats src/sys/fmath.dats src/sys/libc.dats
       src/sys/ret.dats)

compile_unit() {
  local d="$1" b
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${MP_IATS[@]}" -o "$WORK/$b.c" -d "$d" > "$WORK/$b.out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/$b.out"; return 1
  fi
  clang "${CFLAGS[@]}" -w -c -o "$WORK/$b.o" "$WORK/$b.c" > "$WORK/$b.out" 2>&1 || {
    echo "FAIL $d: clang"; grep -A4 "error:" "$WORK/$b.out" | head -n 15; return 1; }
}
pids=()
for d in "${UNITS[@]}"; do compile_unit "$d" & pids+=($!); done
for p in "${pids[@]}"; do wait "$p" || exit 1; done

rc=0
clang "${CFLAGS[@]}" -Werror -Wno-error=unused-but-set-variable -o "$WORK/pure_test" tests/wayland/pure_test.c "$WORK"/*.o || exit 1
"$WORK/pure_test" || rc=1
# shellcheck disable=SC2046
clang "${CFLAGS[@]}" $(pkg-config --cflags xkbcommon) -o "$WORK/keymap_test" tests/wayland/keymap_test.c \
  "$WORK/win_wl_keymap_pure.o" $(pkg-config --libs xkbcommon) || exit 1
LD_LIBRARY_PATH="$(pkg-config --variable=libdir xkbcommon):${LD_LIBRARY_PATH:-}" "$WORK/keymap_test" "$LST" || rc=1
echo "wayland testleri: fail=$rc"
exit $rc
