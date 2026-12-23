#!/usr/bin/env bash
# Olay dongusunun saf adimi icin basliksiz altin test (X sunucusu, libX11, libGL GEREKMEZ; her zaman kosar).
#
# Saf adim (src/window/step_pure.dats), girdi durumu (src/window/input.dats), XI2 saf kararlari
# (src/win_x11/xi2_pure.dats), arayuzun saf birimleri (src/ui/*.dats; GL yorumlayicisi render.dats HARIC) + saf
# moduller (draw_engine, brushes, effect) + sys birimleri, uygulama ile ayni bayraklarla ve ASan + LeakSanitizer ile derlenir ve
# tests/app/app_main.c senaryosuna baglanir. Yorumlayici (window/events.dats), pencere (window/window.dats), XI2
# kabugu (win_x11/xi2.dats), canvas ve gl birimleri DERLENMEZ; baglama komutunda -lX11/-lGL yoktur: saf adim bir etki
# simgesi isteseydi baglama burada basarisiz olurdu. Senaryo cozulmus olaylari ve kabuk yanitlarini verir, saf adimin
# urettigi her plani (canvas GL eylemi, takip isi, cizim duzeni, uyku, cikis, kayit karari, log satiri) yazar; cikti
# tests/app/golden.txt ile bayt bayt ayni olmali; surec sonunda LeakSanitizer sizinti bulmamali.
#
# APP_TRACE_OUT=<dosya> cikti kopyasini birakir. `--print` ciktiyi yazar (golden.txt yalniz bilerek davranis
# degisikliginde guncellenir: `bash tests/app/run.sh --print > tests/app/golden.txt`).
# APP_TEST_SANITIZE (ya da RUNTIME_TEST_SANITIZE): ek derleme/baglama bayraklari.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/app/run.sh [--print]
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
SAN=("${MP_ASAN_FLAGS[@]}" ${APP_TEST_SANITIZE:-${RUNTIME_TEST_SANITIZE:-}})
INCLUDES=("${MP_IATS[@]}")   # scripts/cflags.sh
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O0 -g
        -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}"
        "${SAN[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-app.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

UNITS=(src/draw_engine/brush.dats src/draw_engine/draw_engine.dats src/draw_engine/mapping.dats
       src/draw_engine/rng.dats src/draw_engine/helpers.dats src/draw_engine/color.dats
       src/draw_engine/setting_id.dats src/draw_engine/state_id.dats src/draw_engine/input_id.dats
       src/draw_engine/brush_settings.dats
       src/brushes/catalog.dats src/brushes/classic.dats src/brushes/deevad.dats src/brushes/dieterle.dats
       src/brushes/experimental.dats src/brushes/favorites.dats src/brushes/ramon.dats src/brushes/tanda.dats
       src/brushes/kaerhon.dats src/effect/need.dats src/brushes/brush_art.dats src/brushes/art_dieterle.dats
       src/brushes/art_classic.dats src/brushes/art_deevad.dats src/brushes/art_ramon.dats
       src/brushes/art_experimental.dats src/brushes/art_tanda.dats src/brushes/art_kaerhon.dats
       src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats)
while IFS= read -r f; do
  [ "$f" = src/ui/render.dats ] || UNITS+=("$f")
done < <(find src/ui -name '*.dats' | sort)
UNITS+=(src/window/step_pure.dats src/window/input.dats src/win/win_event_pure.dats src/win_x11/xi2_pure.dats tests/app/app_trace.dats)
for u in "${UNITS[@]}"; do
  case "$u" in
    src/window/step_pure.dats|src/window/input.dats|src/win/win_event_pure.dats|src/win_x11/xi2_pure.dats|tests/app/*) ;;
    src/window/*|src/win*/*|src/surf_*|src/canvas/*|src/gfx*|src/app/*|src/ui/render.dats)
      echo "FAIL birim listesinde kabuk birimi: $u"; exit 1 ;;
  esac
done

CS=()
: > "$WORK/app_dl.h"
for d in "${UNITS[@]}"; do
  [ -f "$d" ] || continue
  b="$(echo "$d" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  CS+=("$WORK/${b}_dats.c")
  if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
    dl="$(grep -o '^[A-Za-z0-9_]*__dynload()' "$WORK/${b}_dats.c" | head -n 1 | sed 's/()$//')"
    [ -n "$dl" ] && echo "DL($dl)" >> "$WORK/app_dl.h"
  fi
done

if ! clang "${CFLAGS[@]}" -Werror -I "$WORK" -c -o "$WORK/app_main.o" tests/app/app_main.c > "$WORK/out" 2>&1; then
  echo "FAIL tests/app/app_main.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
# -lX11/-lXi/-lGL/-lm YOK ve kaydedici GL de YOK: saf adim bir X/GL/canvas-GL ya da libm simgesi isteseydi baglama basarisiz olurdu.
if ! clang "${CFLAGS[@]}" -w -o "$WORK/app_trace" "$WORK/app_main.o" "${CS[@]}" \
     > "$WORK/out" 2>&1; then
  echo "FAIL baglama (saf adim etki simgesi istiyor olabilir)"; grep -E "error|undefined" "$WORK/out" | head -n 20
  exit 1
fi

env "${MP_ASAN_ENV[@]}" \
  "$WORK/app_trace" > "$WORK/trace.txt" 2> "$WORK/stderr"
rc=$?
[ -n "${APP_TRACE_OUT:-}" ] && cp "$WORK/trace.txt" "$APP_TRACE_OUT"
if [ "${1:-}" = "--print" ]; then
  cat "$WORK/trace.txt"
  tail -n 1 "$WORK/stderr" >&2
  exit "$rc"
fi

fail=0
summary="$(tail -n 1 "$WORK/stderr")"
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL app_trace rc=$rc"; head -n 5 "$WORK/stderr"; fi
if ! echo "$summary" | grep -Eq '^app_trace lines=[0-9]+$'; then
  fail=1; echo "FAIL ozet satiri: $summary"
fi
if [ "$(wc -l < "$WORK/stderr")" -ne 1 ]; then
  fail=1; echo "FAIL beklenmeyen stderr satirlari:"; head -n 5 "$WORK/stderr"
fi
if ! cmp -s "$WORK/trace.txt" tests/app/golden.txt; then
  fail=1; echo "FAIL plan izi tests/app/golden.txt ile ayni degil:"
  diff tests/app/golden.txt "$WORK/trace.txt" | head -n 30
else
  echo "ok   app_trace: $(wc -l < "$WORK/trace.txt" | tr -d ' ') satir altin izle ayni ($summary)"
fi
echo "app_tests: fail=$fail"
[ "$fail" -eq 0 ]
