#!/usr/bin/env bash
# sys/fmath islevlerinin matematiksel dogruluk testi (ayrinti: tests/fmath/fmath_main.c basligi). Referans MPFR'dir (libm
# degil): tek degiskenliler (fm_fabsf, fm_floorf, fm_sqrtf, fm_expf; fm_logf alaninda) TUM girdilerde, fm_hypotf /
# fm_fmodf yogun kumeler + 10^9 rastgele ciftte gercek degerin dogru yuvarlanmisiyla (ya da kesin degerle) bit bit
# karsilastirilir; powf_unit ayni kumelerde sadik (MPFR RNDD ya da RNDU). FMATH_POW_K=n: powf_unit'i tum x in [0, 1] icin y = 1/k, k = 1..n ile (varsayilan 4; uzun kosu).
#
# sys/fmath.dats + bagimliliklari (sys/nzfloat.dats) + tests/fmath/fmath_glue.dats (C adli sarmalayicilar) uygulama ile
# ayni sistem bayraklariyla (cmake/c_sysflags.txt; -mfma zorunlu) derlenir ve tests/fmath/fmath_main.c surucusune
# baglanir (-lmpfr -lgmp; nix-shell shell.nix saglar; -lm YOK). Hiz icin -O2 ve sanitizer'siz derlenir (16 is parcacigi).
# Son satir: `fmath_tests: total=N fail=0`.
# Varsayilan HIZLI kip (verify.sh; ornek alt kumeler, birkac dakika); `--full` tam kapsam (tek degiskenliler tum girdi,
# 10^9 rastgele; ~17 dk). verify.sh tam kipi yalniz sys/fmath ya da tests/fmath degistiyse calistirir.
# Tam sayim kaydi (tests/fmath/exhaustive.txt): yesil biten her --full kosusu kaydi yeniden yazar (tek degiskenlilerin
# girdi/fark satirlari, sure ve kanitin dayandigi kaynaklarin sha256'si: KANIT_SRC). Her kipte once kayit denetlenir:
# kaynaklardan biri kayittakinden farkliysa ve kip --full degilse FAIL (bayat kanit; verify.sh bu kaynaklar degistiyse
# zaten --full kosar). Boylece "tum 2^32 girdide MPFR ile ayni" iddiasi koda bagli kalir.
# Kullanim (nix-shell icinde; PATSHOME gerekir): bash tests/fmath/run.sh [--full]
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

RECORD=tests/fmath/exhaustive.txt
KANIT_SRC=(src/sys/fmath.dats src/sys/fmath.sats src/sys/nzfloat.dats src/sys/nzfloat.sats)
stale=0
for f in "${KANIT_SRC[@]}"; do
  want="$(sed -n "s|^sha256 \([0-9a-f]*\) $f\$|\1|p" "$RECORD" 2> /dev/null)"
  [ "$want" = "$(sha256sum "$f" | cut -d' ' -f1)" ] || stale=1
done
if [ "$stale" -eq 1 ] && [ "${1:-}" != "--full" ]; then
  echo "FAIL $RECORD bayat: kanit kaynaklari (${KANIT_SRC[*]}) kayittan farkli; bash tests/fmath/run.sh --full kosun"
  exit 1
fi

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -U_FORTIFY_SOURCE -O2 -g
        -I src -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-fmath.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

UNITS=(src/sys/fmath.dats src/sys/nzfloat.dats tests/fmath/fmath_glue.dats)

CS=()
for d in "${UNITS[@]}"; do
  b="$(echo "$d" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
    echo "FAIL $d: ATS_DYNLOADFLAG 0 degil (bu surucu dynload cagirmaz)"; exit 1
  fi
  CS+=("$WORK/${b}_dats.c")
done

# Aci tablolari (canvas/dab_pure.dats fan_cos/fan_sin N = 16, ui/layout.dats circle_cos/circle_sin N = 20): kollarin
# literalleri $WORK/trig_tables.h'ye cikarilir (`~` -> `-`; `_i` kolu i = N); surucu her girisi MPFR'in gercek
# cos/sin(2 pi i / N) yuvarlamasiyla karsilastirir. Beklenen giris sayisi (2 (17 + 21) = 76) tutmazsa ayristirma hatasi.
trig_rows() { # dosya islev N tur(1 cos, 0 sin)
  awk -v fn="$2" -v n="$3" -v c="$4" '
    $0 ~ "^fn " fn "[{(]" { on = 1; next }
    on && /^[^ ]/ { on = 0 }
    on && /=>/ { i = $2; if (i == "_i") i = n; v = $4; sub(/^~/, "-", v); printf "  {%d, %s, %d, %s},\n", n, i, c, v }
  ' "$1"
}
{
  echo "static const struct { int n, i, is_cos; float v; } TRIG[] = {"
  trig_rows src/canvas/dab_pure.dats fan_cos 16 1; trig_rows src/canvas/dab_pure.dats fan_sin 16 0
  trig_rows src/ui/layout.dats circle_cos 20 1; trig_rows src/ui/layout.dats circle_sin 20 0
  echo "};"
} > "$WORK/trig_tables.h"
if [ "$(grep -c '^  {' "$WORK/trig_tables.h")" -ne 76 ]; then
  echo "FAIL aci tablolari ayristirilamadi ($(grep -c '^  {' "$WORK/trig_tables.h") giris, 76 beklenir)"; exit 1
fi

if ! clang "${CFLAGS[@]}" -I "$WORK" -Werror -c -o "$WORK/fmath_main.o" tests/fmath/fmath_main.c > "$WORK/out" 2>&1; then
  echo "FAIL tests/fmath/fmath_main.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
if ! clang "${CFLAGS[@]}" -w -o "$WORK/fmath_test" "$WORK/fmath_main.o" "${CS[@]}" -lmpfr -lgmp -lpthread > "$WORK/out" 2>&1; then
  echo "FAIL baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20
  exit 1
fi

t_start=$(date +%s)
"$WORK/fmath_test" ${1:+"$1"} > "$WORK/stdout" 2> "$WORK/stderr"
rc=$?
t_sec=$(( $(date +%s) - t_start ))
cat "$WORK/stdout"
summary="$(tail -n 1 "$WORK/stderr")"
fail=0
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL fmath_test rc=$rc"; fi
if ! echo "$summary" | grep -Eq '^fmath_tests: total=[0-9]+ fail=0$'; then
  fail=1; echo "FAIL ozet satiri: $summary"
fi
echo "$summary"
if [ "$fail" -eq 0 ] && [ "${1:-}" = "--full" ]; then
  {
    echo "# tests/fmath/exhaustive.txt: son yesil tam kosu (bash tests/fmath/run.sh --full yazar; elle degistirilmez)."
    echo "# Tek degiskenliler TUM girdide (2^32; fm_logf alanindaki tum girdiler) MPFR'in RNDN yuvarlamasiyla bit bit ayni:"
    echo "# MPFR'a guvenle tam sayim ispati. Asagidaki kaynaklardan biri degisirse kayit bayattir (hizli kip FAIL)."
    grep -E '^ok   (fm_fabsf|fm_floorf|fm_sqrtf|fm_expf|fm_logf|aci_tablo) ' "$WORK/stdout"
    echo "sure_sn $t_sec"
    for f in "${KANIT_SRC[@]}"; do echo "sha256 $(sha256sum "$f" | cut -d' ' -f1) $f"; done
  } > "$RECORD"
  echo "kayit: $RECORD yazildi"
fi
[ "$fail" -eq 0 ]
