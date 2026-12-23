#!/usr/bin/env bash
# ui testleri (X sunucusu ve libGL GEREKMEZ; her zaman kosar).
#
# 1. GL izi (tests/ui/ui_trace.c + ui_trace.dats): ui birimlerinin TAMAMI (src/ui/*.dats) + saf moduller
#    (draw_engine, brushes, effect) + sys birimleri, uygulama ile ayni bayraklarla ve ASan + LeakSanitizer ile derlenir ve ortak
#    kaydedici GL'e (tests/canvas/gl_record.c) ve kaydedici canvas yuzune baglanir: -lGL yoktur, canvas birimi
#    derlenmez. Senaryo her GL cagrisini tam
#    float bitleriyle yazar; izin satir sayisi ve SHA-256'si tests/ui/golden.txt ile ayni olmali. Altin deger,
#    cizimin saf yerlesim + yorumlayici olarak ayrilmasindan ONCEKI agactan (HEAD b79c565) uretilmistir.
# 2. Yerlesim testi (tests/ui/layout_test.dats): GL'siz. Yorumlayici birimi (src/ui/render.dats) ve sahte GL
#    BAGLANMAZ; saf sahnenin imleci (ui/scene.sats SceneCur) test icinde GL'siz cekilir. Isabet testi <-> cizim uyumu: her widget'in
#    cizilen dikdortgeninin icindeki noktalar o widget'a isabet eder; sahnedeki dolgu komutlari yerlesim
#    islevlerinin dikdortgenleriyle aynidir; her yazi (ui/text_art vektor parcalari) komut cercevesine uyar ve
#    kutusuna sigar.
#
# UI_TRACE_OUT=<dosya> izin kopyasini birakir. `--print` altin degeri yazar (yalniz bilerek davranis degisikliginde).
# UI_TEST_SANITIZE (ya da RUNTIME_TEST_SANITIZE): ek derleme/baglama bayraklari (CMake ui_tests hedefi).
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/ui/run.sh [--print]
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
SAN=("${MP_ASAN_FLAGS[@]}" ${UI_TEST_SANITIZE:-${RUNTIME_TEST_SANITIZE:-}})
INCLUDES=("${MP_IATS[@]}")   # scripts/cflags.sh
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O0 -g
        -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}"
        "${SAN[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-ui.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# Saf moduller + sys (canvas/window/gl/x11/app birimi YOK).
BASE_UNITS=(src/draw_engine/brush.dats src/draw_engine/draw_engine.dats src/draw_engine/mapping.dats
       src/draw_engine/rng.dats src/draw_engine/helpers.dats src/draw_engine/color.dats
       src/draw_engine/setting_id.dats src/draw_engine/state_id.dats src/draw_engine/input_id.dats
       src/draw_engine/brush_settings.dats
       src/brushes/catalog.dats src/brushes/classic.dats src/brushes/deevad.dats src/brushes/dieterle.dats
       src/brushes/experimental.dats src/brushes/favorites.dats src/brushes/ramon.dats src/brushes/tanda.dats
       src/brushes/kaerhon.dats src/effect/need.dats src/brushes/brush_art.dats src/brushes/art_dieterle.dats
       src/brushes/art_classic.dats src/brushes/art_deevad.dats src/brushes/art_ramon.dats
       src/brushes/art_experimental.dats src/brushes/art_tanda.dats src/brushes/art_kaerhon.dats
       src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats)
UI_UNITS=()
while IFS= read -r f; do UI_UNITS+=("$f"); done < <(find src/ui -name '*.dats' | sort)
# Yerlesim testi yorumlayicisiz baglanir: GL'e dokunan tek ui birimi budur.
INTERP=src/ui/render.dats
GFX_UNITS=(src/gfx_gl/gl.dats src/gfx_gl/gl_names_pure.dats src/gfx_gl/gl_store.dats src/gfx_gl/gl_ui.dats
           src/canvas/dab_pure.dats src/canvas/tile_pure.dats src/canvas/view_pure.dats)

fail=0
declare -A CFILE

compile_ats() {   # $1 = .dats; C yolunu CFILE'a yazar, dynload adini $WORK/dl_<b> dosyasina
  local d="$1" b dl
  b="$(echo "$d" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; return 1
  fi
  CFILE[$d]="$WORK/${b}_dats.c"
  : > "$WORK/dl_$b"
  if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
    dl="$(grep -o '^[A-Za-z0-9_]*__dynload()' "$WORK/${b}_dats.c" | head -n 1 | sed 's/()$//')"
    [ -n "$dl" ] && echo "DL($dl)" > "$WORK/dl_$b"
  fi
  return 0
}

for u in "${BASE_UNITS[@]}" "${UI_UNITS[@]}" "${GFX_UNITS[@]}" tests/ui/ui_trace.dats tests/ui/layout_test.dats; do
  [ -f "$u" ] || continue
  compile_ats "$u" || exit 1
done

dl_header() {   # $1 = cikti, kalan = birimler
  local out="$1" u b; shift
  : > "$out"
  for u in "$@"; do
    b="$(echo "$u" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||')"
    cat "$WORK/dl_$b" >> "$out"
  done
}

# --- 1. GL izi ---
# Cizim ara katmaninin OpenGL arka ucu (pencere yarisi surf_gl_* haric) ve onun okudugu saf canvas geometrisi.
TRACE_UNITS=("${BASE_UNITS[@]}" "${UI_UNITS[@]}" "${GFX_UNITS[@]}" tests/ui/ui_trace.dats)
mkdir -p "$WORK/trace"
dl_header "$WORK/trace/ui_dl.h" "${TRACE_UNITS[@]}"
CS=()
for u in "${TRACE_UNITS[@]}"; do CS+=("${CFILE[$u]}"); done
if ! clang "${CFLAGS[@]}" -Werror -I "$WORK/trace" -I tests/canvas -c -o "$WORK/ui_trace.o" tests/ui/ui_trace.c > "$WORK/out" 2>&1; then
  echo "FAIL tests/ui/ui_trace.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
# Ortak kaydedici GL (canvas GL iz testiyle ayni dosya).
if ! clang "${CFLAGS[@]}" -Werror -I tests/canvas -c -o "$WORK/gl_record.o" tests/canvas/gl_record.c > "$WORK/out" 2>&1; then
  echo "FAIL tests/canvas/gl_record.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
# -lGL/-lX11/-lm YOK: ui bir GL/X simgesi (kaydedicide olmayan) ya da libm simgesi isteseydi baglama burada basarisiz olurdu.
if ! clang "${CFLAGS[@]}" -w -o "$WORK/ui_trace" "$WORK/ui_trace.o" "$WORK/gl_record.o" "${CS[@]}" \
     > "$WORK/out" 2>&1; then
  echo "FAIL ui_trace baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20; exit 1
fi
env "${MP_ASAN_ENV[@]}" \
  "$WORK/ui_trace" > "$WORK/trace.txt" 2> "$WORK/stderr"
rc=$?
[ -n "${UI_TRACE_OUT:-}" ] && cp "$WORK/trace.txt" "$UI_TRACE_OUT"
lines="$(wc -l < "$WORK/trace.txt" | tr -d ' ')"
sha="$(sha256sum "$WORK/trace.txt" | cut -d' ' -f1)"
summary="$(tail -n 1 "$WORK/stderr")"
if [ "${1:-}" = "--print" ]; then
  echo "lines $lines"
  echo "sha256 $sha"
  echo "$summary"
  exit "$rc"
fi
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL ui_trace rc=$rc"; head -n 5 "$WORK/stderr"; fi
if ! echo "$summary" | grep -Eq '^ui_trace lines=[0-9]+ gl_calls=[0-9]+$'; then
  fail=1; echo "FAIL ui_trace ozet satiri: $summary"
fi
if [ "$(wc -l < "$WORK/stderr")" -ne 1 ]; then
  fail=1; echo "FAIL ui_trace beklenmeyen stderr satirlari:"; head -n 5 "$WORK/stderr"
fi
want_lines="$(sed -n 's/^lines //p' tests/ui/golden.txt)"
want_sha="$(sed -n 's/^sha256 //p' tests/ui/golden.txt)"
if [ -z "$want_lines" ] || [ -z "$want_sha" ]; then
  fail=1; echo "FAIL tests/ui/golden.txt okunamadi"
elif [ "$lines" != "$want_lines" ] || [ "$sha" != "$want_sha" ]; then
  fail=1; echo "FAIL ui GL izi altin degerden farkli: lines=$lines sha256=$sha (beklenen lines=$want_lines sha256=$want_sha)"
else
  echo "ok   ui_trace: lines=$lines sha256=$sha ($summary)"
fi

# --- 2. GL'siz yerlesim testi ---
if [ -f tests/ui/layout_test.dats ]; then
  LAYOUT_UNITS=("${BASE_UNITS[@]}")
  for u in "${UI_UNITS[@]}"; do [ "$u" = "$INTERP" ] || LAYOUT_UNITS+=("$u"); done
  LAYOUT_UNITS+=(tests/ui/layout_test.dats)
  mkdir -p "$WORK/layout"
  dl_header "$WORK/layout/ui_dl.h" "${LAYOUT_UNITS[@]}"
  CS=()
  for u in "${LAYOUT_UNITS[@]}"; do CS+=("${CFILE[$u]}"); done
  if ! clang "${CFLAGS[@]}" -Werror -I "$WORK/layout" -c -o "$WORK/layout_main.o" tests/ui/layout_main.c \
       > "$WORK/out" 2>&1; then
    echo "FAIL tests/ui/layout_main.c: clang"; head -n 30 "$WORK/out"; exit 1
  fi
  # GL kaydedicisi de -lGL de YOK: saf ui birimlerinden biri gl* isteseydi baglama basarisiz olurdu. -lm surucunun floorf'u icin.
  if ! clang "${CFLAGS[@]}" -w -o "$WORK/layout_test" "$WORK/layout_main.o" "${CS[@]}" -lm \
       > "$WORK/out" 2>&1; then
    fail=1; echo "FAIL layout_test baglama (saf ui birimi GL/canvas simgesi istiyor olabilir)"
    grep -E "error|undefined" "$WORK/out" | head -n 20
  else
    env "${MP_ASAN_ENV[@]}" "$WORK/layout_test" > "$WORK/layout.txt" 2>&1
    lrc=$?
    if [ "$lrc" -ne 0 ] || ! tail -n 1 "$WORK/layout.txt" | grep -Eq '^layout_test ok checks=[0-9]+$'; then
      fail=1; echo "FAIL layout_test rc=$lrc"; grep -v '^ok ' "$WORK/layout.txt" | head -n 20
    else
      echo "ok   $(tail -n 1 "$WORK/layout.txt" | sed "s/^layout_test ok /layout_test: /")"
    fi
  fi
fi

echo "ui_tests: fail=$fail"
[ "$fail" -eq 0 ]
