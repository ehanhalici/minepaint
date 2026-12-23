#!/usr/bin/env bash
# Isletim sistemi katmaninin testleri (sys/{clock_io,fs_io,log_io}.sats):
#  1. sozlesme (contract.dats): ayni program secili gercek arka uca (src/os_<ad>) ve sahte arka uca (tests/os/fake) baglanir;
#     ikisinin ciktisi bayt bayt aynidir. Dolu disk: POSIX'te gecici dosya /dev/full'a baglidir.
#  2. oturum (session.dats, session_main.c): gercek session_save/session_load sahte arka ucla, POSIX arka ucu olmadan.
#  3. sahte arka ucla uretilen nesneler hicbir isletim sistemi islevi istemez.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/os/run.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_IATS, MP_SYSFLAGS, MP_SYS_UNITS, MP_ASAN_FLAGS, MP_ASAN_ENV
[ -n "${PATSHOME:-}" ] || { echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2; exit 1; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-os.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
SAN=("${MP_ASAN_FLAGS[@]}" -fsanitize=undefined -fno-sanitize-recover=undefined)
CFLAGS=(-std=gnu99 -U_FORTIFY_SOURCE -O1 -g -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" "${MP_SYSFLAGS[@]}" "${SAN[@]}")

# sys/stdio.dats gercek arka uclarin ISO C yarisidir: sahte arka uc onun yuzlerini kendi gercekler.
REAL=(src/sys/stdio.dats) NEUTRAL=()
for d in "${MP_SYS_UNITS[@]}"; do case "$d" in src/sys/stdio.dats) ;; src/os_*) REAL+=("$d") ;; *) NEUTRAL+=("$d") ;; esac; done
NEUTRAL+=(src/sys/effect_root.dats)
FAKE=(tests/os/fake/fake_os.dats)
APP=(src/window/effects.dats src/effect/need.dats src/draw_engine/*.dats src/brushes/*.dats tests/os/session.dats)
for d in src/ui/*.dats; do [ "$d" = src/ui/render.dats ] || APP+=("$d"); done

obj() { echo "$WORK/$(echo "$1" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||').o"; }
one() {
  local d="$1" o; o="$(obj "$1")"; local c="${o%.o}_dats.c"
  patsopt "${MP_IATS[@]}" -o "$c" -d "$d" > "$o.out" 2>&1 && clang "${CFLAGS[@]}" -w -c -o "$o" "$c" >> "$o.out" 2>&1 \
    || { echo "FAIL $d"; head -n 15 "$o.out"; return; }
  grep -q '^#define ATS_DYNLOADFLAG 0' "$d" || grep -o '^[A-Za-z0-9_]*__dynload()' "$c" | head -n 1 | sed 's/()$//; s/.*/DL(&)/' > "$o.dl"
}
for d in "${REAL[@]}" "${NEUTRAL[@]}" "${FAKE[@]}" "${APP[@]}" tests/os/contract.dats; do
  while [ "$(jobs -rp | wc -l)" -ge "${MP_TEST_JOBS:-8}" ]; do wait -n; done
  one "$d" &
done
wait
objs() { local d; for d in "$@"; do obj "$d"; done; }
link() { local out="$1"; shift; clang "${CFLAGS[@]}" -Wall -Wextra -Wshadow -pedantic -Werror -I "$WORK" -I tests/os -o "$WORK/$out" "$@" > "$WORK/$out.out" 2>&1 \
  || { echo "FAIL baglama $out"; grep -E "error|undefined" "$WORK/$out.out" | head -n 20; exit 1; }; }
rm -f "$(obj tests/os/contract.dats).dl"
cat "$WORK"/*.dl > "$WORK/os_dl.h" 2> /dev/null

fail=0
mapfile -t N_O < <(objs "${NEUTRAL[@]}"); mapfile -t R_O < <(objs "${REAL[@]}"); mapfile -t F_O < <(objs "${FAKE[@]}"); mapfile -t A_O < <(objs "${APP[@]}")
link real "$(obj tests/os/contract.dats)" "${N_O[@]}" "${R_O[@]}"
link fake "$(obj tests/os/contract.dats)" "${N_O[@]}" "${F_O[@]}" tests/os/fake/fake_fs.c tests/os/fake/fake_full.c
link session tests/os/session_main.c tests/os/fake/fake_fs.c "${A_O[@]}" "${N_O[@]}" "${F_O[@]}"

# contract IKILI SENARYO: cikti $WORK/IKILI.SENARYO, gunluk .err
contract() {
  local home="$WORK/home_$1_$2"
  mkdir -p "$home"
  if [ "$2" = full ] && [ "$1" = real ]; then
    mkdir -p "$home/.config/minepaint"
    printf 'eski\n' > "$home/.config/minepaint/session.conf"
    ln -s /dev/full "$home/.config/minepaint/session.conf.tmp"
  fi
  env "${MP_ASAN_ENV[@]}" HOME="$home" FAKE_LOG_STDERR=1 OS_TEST="$2" "$WORK/$1" > "$WORK/$1.$2" 2> "$WORK/$1.$2.err" || { fail=1; echo "FAIL sozlesme $1 $2"; cat "$WORK/$1.$2" "$WORK/$1.$2.err"; }
  [ "$(cat "$WORK/$1.$2.err")" = "gunluk satiri" ] || { fail=1; echo "FAIL gunluk $1 $2"; cat "$WORK/$1.$2.err"; }
}
for s in files full; do
  contract real "$s"; contract fake "$s"
  if cmp -s "$WORK/real.$s" "$WORK/fake.$s" && tail -n 1 "$WORK/real.$s" | grep -q '^os_contract: GECTI$'; then
    echo "ok   sozlesme $s: $(grep -c '^ok ' "$WORK/real.$s") iddia, os_$MP_OS ve sahte arka uc ayni"
  else fail=1; echo "FAIL sozlesme $s"; diff "$WORK/real.$s" "$WORK/fake.$s"; fi
done

env "${MP_ASAN_ENV[@]}" "$WORK/session" 2> "$WORK/session.err" || { fail=1; echo "FAIL oturum"; }
if tail -n 1 "$WORK/session.err" | grep -Eq '^os_session: total=[0-9]+ fail=0$'; then echo "ok   $(tail -n 1 "$WORK/session.err")"; else fail=1; head -n 30 "$WORK/session.err"; fi

# Tarafsiz birimler + sahte arka uc: isletim sistemi islevi istemez.
bad="$(nm -u "${A_O[@]}" "${N_O[@]}" "${F_O[@]}" | awk '{print $NF}' | sort -u \
  | grep -Ex '(fopen|fclose|fputs|fgets|fflush|ferror|fileno|fsync|rename|unlink|remove|mkdir|open|close|read|write|stat|fstat|clock_gettime|nanosleep|usleep|time|gettimeofday|poll|select|mmap)' || true)"
if [ -z "$bad" ]; then echo "ok   tarafsiz nesneler isletim sistemi islevi istemiyor"; else fail=1; echo "FAIL tarafsiz nesneler istiyor:" $bad; fi
echo "os_tests: fail=$fail"
exit "$fail"
