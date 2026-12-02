#!/usr/bin/env bash
# Firca motoru altin testi (X sunucusu, GL ve X11 kutuphanesi GEREKMEZ; her zaman kosar).
#
# Saf motor (draw_engine) + firca katalogu (brushes) + sys birimleri, uygulama ile AYNI ayirici ve bayraklarla
# (ATS_MEMALLOC_USER, cmake/c_sysflags.txt + cprelude.h -include, src/sys/memalloc.c) derlenir ve GL kabugunun yerine
# gecen kaydedici surucuye (tests/engine/engine_trace.c) baglanir. Baglama komutunda -lX11/-lGL yoktur ve
# canvas/ui/window/gl/x11/app birimi derlenmez: motor bunlardan bir simge isteseydi baglama basarisiz olurdu.
# Surucu deterministik bir vurus senaryosu kosar ve her dab'i tam float bitleriyle yazar; izin satir sayisi ve
# SHA-256'si tests/engine/golden.txt ile karsilastirilir. Ayrica firca arenasi birakildiktan sonra sayan ayiricinin
# canli blok sayisi 0 olmali ve hicbir hareket MAX_DABS_PER_MOTION tavaninda kesilmemeli (truncated=0; tavanin
# kendisi gercek kabukla tests/canvas/dab_limit.c'de sinanir).
#
# Altin deger refactor oncesi agactan (HEAD 1aa5340: motor dab'i kendisi cizerken, draw_dab_on saplamasi) uretilen
# izdir. Motorun float davranisi bilerek degistirilirse yeni deger `tests/engine/run.sh --print` ile alinir ve
# gerekcesiyle commit edilir. ENGINE_TRACE_OUT=<dosya> izin kopyasini birakir (inceleme icin).
# ENGINE_TEST_SANITIZE (ya da RUNTIME_TEST_SANITIZE): ek derleme/baglama bayraklari (CMake engine_tests hedefi).
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/engine/run.sh [--print]
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS: cmake/c_sysflags.txt (tek liste)

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

# shellcheck disable=SC2206
SAN=(${ENGINE_TEST_SANITIZE:-${RUNTIME_TEST_SANITIZE:-}})
INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O0 -g
        -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}" -include src/sys/cprelude.h -DATS_MEMALLOC_USER
        "${SAN[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-engine.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# Yalniz motor + katalog + sys. Burada canvas/ui/window/gl/x11/app birimi YOKTUR.
UNITS=(src/draw_engine/brush.dats src/draw_engine/draw_engine.dats src/draw_engine/mapping.dats
       src/draw_engine/rng.dats src/draw_engine/helpers.dats src/draw_engine/color.dats
       src/draw_engine/setting_id.dats src/draw_engine/state_id.dats src/draw_engine/input_id.dats
       src/draw_engine/brush_settings.dats
       src/brushes/catalog.dats src/brushes/classic.dats src/brushes/deevad.dats src/brushes/dieterle.dats
       src/brushes/experimental.dats src/brushes/favorites.dats src/brushes/ramon.dats src/brushes/tanda.dats
       src/brushes/kaerhon.dats
       src/sys/libc.dats src/sys/text_io.dats src/sys/nzfloat.dats)
for u in "${UNITS[@]}"; do
  case "$u" in src/draw_engine/*|src/brushes/*|src/sys/*) ;; *) echo "FAIL birim listesi motor disi: $u"; exit 1 ;; esac
done

CS=()
: > "$WORK/engine_dl.h"
for d in "${UNITS[@]}"; do
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  CS+=("$WORK/${b}_dats.c")
  # Dynload adlari mutlak yoldan turetilir (patsopt); ATS_DYNLOADFLAG 0 olmayan birimler surucude baslatilir.
  if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
    dl="$(grep -o '^[A-Za-z0-9_]*__dynload()' "$WORK/${b}_dats.c" | head -n 1 | sed 's/()$//')"
    [ -n "$dl" ] && echo "DL($dl)" >> "$WORK/engine_dl.h"
  fi
done

# Surucu dosyalarinda uyarilar hatadir; uretilen ATS C'si uygulamadaki gibi uyari verebilir. Ikinci surucu
# (tests/engine/aa_unbounded.c) anti-alias paydasinin sifir oldugu durumun spesifikasyonudur (altin izden bagimsiz).
for f in engine_trace aa_unbounded; do
  if ! clang "${CFLAGS[@]}" -Werror -I "$WORK" -c -o "$WORK/$f.o" "tests/engine/$f.c" > "$WORK/out" 2>&1; then
    echo "FAIL tests/engine/$f.c: clang"; head -n 30 "$WORK/out"; exit 1
  fi
  # -lX11/-lXi/-lGL YOK: motor bir GL/X simgesi isteseydi baglama burada basarisiz olurdu.
  if ! clang "${CFLAGS[@]}" -w -o "$WORK/$f" "$WORK/$f.o" "${CS[@]}" src/sys/memalloc.c -lm > "$WORK/out" 2>&1; then
    echo "FAIL baglama (motor GL/X11/kabuk simgesi istiyor olabilir)"; grep -E "error|undefined" "$WORK/out" | head -n 20
    exit 1
  fi
done

env -u MINEPAINT_MEMCHECK -u MINEPAINT_ALLOC_FAIL_AT \
  ASAN_OPTIONS="detect_leaks=1:abort_on_error=0" UBSAN_OPTIONS="print_stacktrace=1:halt_on_error=1" \
  "$WORK/engine_trace" > "$WORK/trace" 2> "$WORK/stderr"
rc=$?
[ -n "${ENGINE_TRACE_OUT:-}" ] && cp "$WORK/trace" "$ENGINE_TRACE_OUT"
lines="$(wc -l < "$WORK/trace" | tr -d ' ')"
sha="$(sha256sum "$WORK/trace" | cut -d' ' -f1)"
summary="$(tail -n 1 "$WORK/stderr")"

if [ "${1:-}" = "--print" ]; then
  echo "lines $lines"
  echo "sha256 $sha"
  echo "$summary"
  exit "$rc"
fi

fail=0
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL surucu rc=$rc"; head -n 5 "$WORK/stderr"; fi
if ! echo "$summary" | grep -Eq '^engine_trace dabs=[0-9]+ live_blocks=0 truncated=0$'; then
  fail=1; echo "FAIL ozet satiri (canli blok 0 / kesilen hareket 0 bekleniyor): $summary"
fi
if [ "$(wc -l < "$WORK/stderr")" -ne 1 ]; then
  fail=1; echo "FAIL beklenmeyen stderr satirlari:"; head -n 5 "$WORK/stderr"
fi
want_lines="$(sed -n 's/^lines //p' tests/engine/golden.txt)"
want_sha="$(sed -n 's/^sha256 //p' tests/engine/golden.txt)"
if [ -z "$want_lines" ] || [ -z "$want_sha" ]; then
  fail=1; echo "FAIL tests/engine/golden.txt okunamadi"
elif [ "$lines" != "$want_lines" ] || [ "$sha" != "$want_sha" ]; then
  fail=1; echo "FAIL dab izi altin degerden farkli: lines=$lines sha256=$sha (beklenen lines=$want_lines sha256=$want_sha)"
fi
[ "$fail" -eq 0 ] && echo "ok   engine_trace: lines=$lines sha256=$sha ($summary)"

env -u MINEPAINT_MEMCHECK -u MINEPAINT_ALLOC_FAIL_AT \
  ASAN_OPTIONS="detect_leaks=1:abort_on_error=0" UBSAN_OPTIONS="print_stacktrace=1:halt_on_error=1" \
  "$WORK/aa_unbounded" > "$WORK/aa" 2> "$WORK/aa_err"
arc=$?
cat "$WORK/aa"
if [ "$arc" -ne 0 ]; then fail=1; echo "FAIL aa_unbounded rc=$arc"; head -n 5 "$WORK/aa_err"; fi
if grep -q '^FAIL' "$WORK/aa"; then fail=1; fi
if [ -s "$WORK/aa_err" ]; then fail=1; echo "FAIL aa_unbounded stderr:"; head -n 5 "$WORK/aa_err"; fi
echo "engine_tests: fail=$fail"
[ "$fail" -eq 0 ]
