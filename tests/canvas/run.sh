#!/usr/bin/env bash
# Canvas GL iz testi (X sunucusu ve libGL GEREKMEZ; her zaman kosar).
#
# GERCEK canvas birimleri (src/canvas/*.dats: GL kabugu ve saf dosyalari) + gl/gl.dats + firca motoru + katalog + sys
# birimleri uygulama ile AYNI bayraklarla (cmake/c_sysflags.txt: ATS libc ayiricisi) ve ASan + LeakSanitizer ile derlenir ve kaydedici GL'e (tests/canvas/gl_record.c) baglanir: -lGL/-lX11 YOKTUR, canvas
# kaydedicide olmayan bir GL simgesi isteseydi baglama basarisiz olurdu. Surucu (tests/canvas/canvas_trace.c)
# yalniz canvas'in acik yuzunu kullanan deterministik bir senaryo kosar; her GL cagrisi tam arguman bitleriyle
# yazilir. Izin satir sayisi ve SHA-256'si tests/canvas/golden.txt ile ayni olmali; surec sonunda LeakSanitizer
# sizinti bulmamali.
#
# Ikinci surucu (tests/canvas/dab_limit.c): hareket basina dab tavaninin (MAX_DABS_PER_MOTION) spesifikasyonu:
# tavani asan hareket tam MAX_DABS_PER_MOTION dab cizip kesilir, ret verisi (cv_take_dab_limit) bir kez doner ve
# sonraki vurus normal boyar. Bu surucunun ciktisi altin ize dahil DEGILDIR (kendi iddialarini yazar).
#
# Ucuncu surucu (tests/canvas/dab_limit_report.c + limit_report.dats): dab_limit uctan uca: ayni gercek canvas'ta tek dev
# hareket tavana ulasir ve kare sonu raporu kabugun saf yolundan (window/step_pure.sats frame_reject_kind_at /
# frame_reject_due / frame_reject_line) TAM bir dab_limit satiri yazar, sonraki kare bos. Bu surucu icin ek olarak
# effect/need, ui (render haric), window/step_pure, window/input ve x11/xi2_pure baglanir (X/GL kabugu yok).
#
# Altin deger, canvas'in saf cekirdek / GL kabugu ayrimindan ONCEKI agactan (HEAD b79c565) ayni senaryoyla
# uretilmistir. GL davranisi bilerek degistirilirse yeni deger `tests/canvas/run.sh --print` ile alinir ve gerekcesiyle
# commit edilir. CANVAS_TRACE_OUT=<dosya> izin kopyasini birakir (inceleme icin).
# CANVAS_TEST_SANITIZE (ya da RUNTIME_TEST_SANITIZE): ek derleme/baglama bayraklari (CMake canvas_tests hedefi).
# CANVAS_TEST_ONLY_TRACE=1: yalniz iz surucusu (dab_limit surucusu olmayan eski agacta altin deger uretmek icin).
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/canvas/run.sh [--print]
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
SAN=("${MP_ASAN_FLAGS[@]}" ${CANVAS_TEST_SANITIZE:-${RUNTIME_TEST_SANITIZE:-}})
INCLUDES=("${MP_IATS[@]}")   # scripts/cflags.sh
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O0 -g
        -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}"
        "${SAN[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-canvas.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# canvas + gl sarmalayicilari + motor + katalog + sys. ui/window/x11/app birimi YOKTUR.
UNITS=(src/canvas/*.dats src/gfx_gl/gl.dats src/gfx_gl/gl_names_pure.dats src/gfx_gl/gl_store.dats src/gfx_gl/gl_ui.dats
       src/draw_engine/brush.dats src/draw_engine/draw_engine.dats src/draw_engine/mapping.dats
       src/draw_engine/rng.dats src/draw_engine/helpers.dats src/draw_engine/color.dats
       src/draw_engine/setting_id.dats src/draw_engine/state_id.dats src/draw_engine/input_id.dats
       src/draw_engine/brush_settings.dats
       src/brushes/catalog.dats src/brushes/classic.dats src/brushes/deevad.dats src/brushes/dieterle.dats
       src/brushes/experimental.dats src/brushes/favorites.dats src/brushes/ramon.dats src/brushes/tanda.dats
       src/brushes/kaerhon.dats src/brushes/brush_art.dats src/brushes/art_dieterle.dats
       src/brushes/art_classic.dats src/brushes/art_deevad.dats src/brushes/art_ramon.dats
       src/brushes/art_experimental.dats src/brushes/art_tanda.dats src/brushes/art_kaerhon.dats
       src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats)
for u in "${UNITS[@]}"; do
  case "$u" in src/canvas/*|src/gfx_gl/gl*.dats|src/draw_engine/*|src/brushes/*|src/sys/*) ;;
    *) echo "FAIL birim listesi kapsam disi: $u"; exit 1 ;; esac
done

CS=()
: > "$WORK/canvas_dl.h"
for d in "${UNITS[@]}"; do
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  CS+=("$WORK/${b}_dats.c")
  # Dynload adlari mutlak yoldan turetilir (patsopt); ATS_DYNLOADFLAG 0 olmayan birimler surucude baslatilir.
  if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
    dl="$(grep -o '^[A-Za-z0-9_]*__dynload()' "$WORK/${b}_dats.c" | head -n 1 | sed 's/()$//')"
    [ -n "$dl" ] && echo "DL($dl)" >> "$WORK/canvas_dl.h"
  fi
done

# dab_limit_report surucusunun ek birimleri (kabugun kare raporunun saf yolu). Kabuk birimi (window/events.dats,
# window/window.dats, win_x11/xi2.dats, ui/render_gl.dats) bu listeye giremez.
EXTRA=(src/effect/need.dats src/window/step_pure.dats src/window/input.dats src/win/win_event_pure.dats src/win_x11/xi2_pure.dats)
while IFS= read -r f; do
  [ "$f" = src/ui/render.dats ] || EXTRA+=("$f")
done < <(find src/ui -name '*.dats' | sort)
EXTRA+=(tests/canvas/limit_report.dats)
CS_EXTRA=()
cp "$WORK/canvas_dl.h" "$WORK/limit_dl.h"
if [ "${CANVAS_TEST_ONLY_TRACE:-0}" != "1" ]; then
  for d in "${EXTRA[@]}"; do
    case "$d" in src/window/events.dats|src/window/window.dats|src/win_x11/xi2.dats|src/ui/render.dats)
      echo "FAIL ek birim listesinde kabuk birimi: $d"; exit 1 ;; esac
    b="x_$(echo "$d" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||')"
    if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
      echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
    fi
    CS_EXTRA+=("$WORK/${b}_dats.c")
    if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
      dl="$(grep -o '^[A-Za-z0-9_]*__dynload()' "$WORK/${b}_dats.c" | head -n 1 | sed 's/()$//')"
      [ -n "$dl" ] && echo "DL($dl)" >> "$WORK/limit_dl.h"
    fi
  done
fi

# Surucu ve kaydedici dosyalarinda uyarilar hatadir; uretilen ATS C'si uygulamadaki gibi uyari verebilir.
DRIVERS=(canvas_trace)
[ "${CANVAS_TEST_ONLY_TRACE:-0}" = "1" ] || DRIVERS+=(dab_limit dab_limit_report)
for f in gl_record "${DRIVERS[@]}"; do
  if ! clang "${CFLAGS[@]}" -Werror -I "$WORK" -I tests/canvas -c -o "$WORK/$f.o" "tests/canvas/$f.c" \
       > "$WORK/out" 2>&1; then
    echo "FAIL tests/canvas/$f.c: clang"; head -n 30 "$WORK/out"; exit 1
  fi
done
# -lGL/-lX11/-lXi YOK: canvas kaydedicide olmayan bir GL simgesi isteseydi baglama burada basarisiz olurdu.
for f in "${DRIVERS[@]}"; do
  extra=()
  [ "$f" = dab_limit_report ] && extra=("${CS_EXTRA[@]}")
  # -lm yalniz kendi libm cagrisi olan suruculere (canvas_trace, dab_limit); dab_limit_report libm'siz baglanir: canvas
  # birimleri libm simgesi istemez (sys/fmath).
  case "$f" in canvas_trace|dab_limit) extra+=(-lm) ;; esac
  if ! clang "${CFLAGS[@]}" -w -o "$WORK/$f" "$WORK/$f.o" "$WORK/gl_record.o" "${CS[@]}" "${extra[@]}" \
       > "$WORK/out" 2>&1; then
    echo "FAIL baglama ($f; canvas kaydedici disi GL/X11/kabuk simgesi istiyor olabilir)"
    grep -E "error|undefined" "$WORK/out" | head -n 20
    exit 1
  fi
done

run_env() {
  env "${MP_ASAN_ENV[@]}" "$@"
}

run_env "$WORK/canvas_trace" > "$WORK/trace" 2> "$WORK/stderr"
rc=$?
[ -n "${CANVAS_TRACE_OUT:-}" ] && cp "$WORK/trace" "$CANVAS_TRACE_OUT"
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
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL canvas_trace rc=$rc"; head -n 5 "$WORK/stderr"; fi
if ! echo "$summary" | grep -Eq '^canvas_trace gl_calls=[0-9]+$'; then
  fail=1; echo "FAIL ozet satiri: $summary"
fi
if [ "$(wc -l < "$WORK/stderr")" -ne 1 ]; then
  fail=1; echo "FAIL beklenmeyen stderr satirlari:"; head -n 5 "$WORK/stderr"
fi
want_lines="$(sed -n 's/^lines //p' tests/canvas/golden.txt)"
want_sha="$(sed -n 's/^sha256 //p' tests/canvas/golden.txt)"
if [ -z "$want_lines" ] || [ -z "$want_sha" ]; then
  fail=1; echo "FAIL tests/canvas/golden.txt okunamadi"
elif [ "$lines" != "$want_lines" ] || [ "$sha" != "$want_sha" ]; then
  fail=1; echo "FAIL GL izi altin degerden farkli: lines=$lines sha256=$sha (beklenen lines=$want_lines sha256=$want_sha)"
fi
[ "$fail" -eq 0 ] && echo "ok   canvas_trace: lines=$lines sha256=$sha ($summary)"

if [ "${CANVAS_TEST_ONLY_TRACE:-0}" != "1" ]; then
  run_env "$WORK/dab_limit" > "$WORK/limit" 2> "$WORK/limit_err"
  lrc=$?
  cat "$WORK/limit"
  if [ "$lrc" -ne 0 ]; then fail=1; echo "FAIL dab_limit rc=$lrc"; head -n 5 "$WORK/limit_err"; fi
  if grep -q '^FAIL' "$WORK/limit"; then fail=1; fi
  if [ -s "$WORK/limit_err" ]; then fail=1; echo "FAIL dab_limit stderr:"; head -n 5 "$WORK/limit_err"; fi
  run_env "$WORK/dab_limit_report" > "$WORK/report" 2> "$WORK/report_err"
  rrc=$?
  cat "$WORK/report"
  if [ "$rrc" -ne 0 ]; then fail=1; echo "FAIL dab_limit_report rc=$rrc"; head -n 5 "$WORK/report_err"; fi
  if grep -q '^FAIL' "$WORK/report"; then fail=1; fi
  if [ -s "$WORK/report_err" ]; then fail=1; echo "FAIL dab_limit_report stderr:"; head -n 5 "$WORK/report_err"; fi
fi
echo "canvas_tests: fail=$fail"
[ "$fail" -eq 0 ]
