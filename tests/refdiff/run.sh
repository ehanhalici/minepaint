#!/usr/bin/env bash
# Referans fark testi: bizim firca motorumuz gercek libmypaint 1.6.1'e karsi (Faz 8 madde 2).
#
# tests/refdiff/refdiff.c ayni surecte iki motoru kosar (bizim draw_engine + brushes + sys birimleri, tests/engine/run.sh
# ile ayni birim listesi ve sistem bayraklari; libmypaint pkg-config ile baglanir) ve tests/engine senaryosunun
# orneklerini ikisine verir; dab dizileri bit duzeyinde karsilastirilir. Katalog yuklemesi -Wl,--wrap ile libmypaint'e
# aynalanir; uc kip (ref / neu / ncr) ve girdi hizalamasi refdiff.c basligindadir. Rapor satirlari bolum basinadir.
#
# Gecme kosulu: her exact OLMAYAN bolum tests/refdiff/expected.txt'te AYNI durum ve AYNI ilk fark konumuyla listelenmis
# ve gozlenen en buyuk ulp farki listedeki sinirin altinda olmali; listede olup artik exact (ya da raporda olmayan)
# satir BAYATTIR ve basarisizdir (liste her zaman gercek sapma kumesidir). `defaults`/`missing` satirlari da listede
# olmali. total satirinda truncated=0 ve ref_overflow=0 olmali; surucu stderr'i bos olmali.
#
# Kullanim (nix-shell icinde; libmypaint 1.6.1 ve pkg-config gerekir, shell.nix'te yoksa dis kabuk eklenir):
#   nix-shell -p libmypaint pkg-config --run "nix-shell --run 'bash tests/refdiff/run.sh'"
#   bash tests/refdiff/run.sh --print   expected.txt bicimi + sebep kodlari (6 ek notrleme kosusu; gerekce ister)
# REFDIFF_OUT=<dosya>: raporun kopyasi. REFDIFF_KEEP=<dosya>: derlenen surucunun kopyasi (inceleme; refdiff.c basligi).
# REFDIFF_OPT=<n>: derleme -O duzeyi (varsayilan 2; -O0 ile rapor bayt bayt aynidir: -ffp-contract=off, SSE).
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi
if ! pkg-config --exists libmypaint 2>/dev/null; then
  echo "FAIL refdiff: libmypaint bulunamadi (nix-shell -p libmypaint pkg-config)"; exit 1
fi
MPV="$(pkg-config --modversion libmypaint)"
if [ "$MPV" != "1.6.1" ]; then
  echo "FAIL refdiff: libmypaint $MPV (beklenen 1.6.1; expected.txt bu surume gore)"; exit 1
fi
# shellcheck disable=SC2207
MP_CFLAGS=($(pkg-config --cflags libmypaint))
# shellcheck disable=SC2207
MP_LIBS=($(pkg-config --libs libmypaint))
MP_LIBDIR="$(pkg-config --variable=libdir libmypaint)"

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
CFLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -U_FORTIFY_SOURCE -O${REFDIFF_OPT:-2} -g
        -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
        "${MP_SYSFLAGS[@]}")
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-refdiff.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# tests/engine/run.sh ile ayni motor + katalog + sys birimleri; fmath_glue ncr kipinin t_fm_* adlarini verir.
UNITS=(src/draw_engine/brush.dats src/draw_engine/draw_engine.dats src/draw_engine/mapping.dats
       src/draw_engine/rng.dats src/draw_engine/helpers.dats src/draw_engine/color.dats
       src/draw_engine/setting_id.dats src/draw_engine/state_id.dats src/draw_engine/input_id.dats
       src/draw_engine/brush_settings.dats
       src/brushes/catalog.dats src/brushes/classic.dats src/brushes/deevad.dats src/brushes/dieterle.dats
       src/brushes/experimental.dats src/brushes/favorites.dats src/brushes/ramon.dats src/brushes/tanda.dats
       src/brushes/kaerhon.dats
       src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats
       tests/fmath/fmath_glue.dats)

CS=()
: > "$WORK/engine_dl.h"
for d in "${UNITS[@]}"; do
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  if ! patsopt "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/out" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/out"; exit 1
  fi
  CS+=("$WORK/${b}_dats.c")
  if ! grep -q '^#define ATS_DYNLOADFLAG 0' "$d"; then
    dl="$(grep -o '^[A-Za-z0-9_]*__dynload()' "$WORK/${b}_dats.c" | head -n 1 | sed 's/()$//')"
    [ -n "$dl" ] && echo "DL($dl)" >> "$WORK/engine_dl.h"
  fi
done

# Kimlik tablolari kaynaktan: ayar cname'leri (bizim sira) ve girdi kurucu adlari (bizim sira).
{
  grep -o 'cname = "[a-z0-9_]*"' src/draw_engine/brushsettings_fill.hats | sed 's/^cname = \(.*\)$/SET(\1)/'
  sed -n 's/^ *| \(In[A-Za-z0-9]*\)$/INP("\1")/p' src/draw_engine/input_id.sats
} > "$WORK/refdiff_ids.h"

# -fno-builtin: surucu expf/logf/powf'u kendisi tanimlar (ncr kipi araya girmesi; refdiff.c).
if ! clang "${CFLAGS[@]}" "${MP_CFLAGS[@]}" -fno-builtin -Werror -I "$WORK" -c -o "$WORK/refdiff.o" \
     tests/refdiff/refdiff.c > "$WORK/out" 2>&1; then
  echo "FAIL tests/refdiff/refdiff.c: clang"; head -n 30 "$WORK/out"; exit 1
fi
OBJS=()
for c in "${CS[@]}"; do
  o="${c%.c}.o"
  if ! clang "${CFLAGS[@]}" -w -c -o "$o" "$c" > "$WORK/out" 2>&1; then
    echo "FAIL derleme $c"; head -n 20 "$WORK/out"; exit 1
  fi
  OBJS+=("$o")
done
# libmypaint ic simgelerini de disa acar (rng_double_next, rand_gauss, hsv_to_rgb_float ...). Ayni adli bizim simgeler
# yurutulebilir dosyada tanimli olursa dinamik baglayici libmypaint'in KENDI cagrilarini da bizimkilere yonlendirir
# (ELF araya girme). Cakisan adlar bizim nesnelerde (tanim ve basvurular) refdiff_ours_ onekiyle yeniden adlandirilir.
nm -D --defined-only "$MP_LIBDIR/libmypaint.so" | awk '{print $NF}' | sort -u > "$WORK/mp_syms"
nm -g --defined-only "${OBJS[@]}" | awk 'NF == 3 {print $3}' | sort -u > "$WORK/our_syms"
comm -12 "$WORK/mp_syms" "$WORK/our_syms" | sed 's/.*/& refdiff_ours_&/' > "$WORK/clash"
if [ -s "$WORK/clash" ]; then
  for o in "${OBJS[@]}"; do objcopy --redefine-syms="$WORK/clash" "$o"; done
fi
WRAP=()
for s in draw_engine_brush_set_base_value draw_engine_brush_set_mapping_n draw_engine_brush_set_mapping_point \
         draw_engine_brush_prepare_load; do
  WRAP+=("-Wl,--wrap=$s")
done
if ! clang "${CFLAGS[@]}" -w -o "$WORK/refdiff" "$WORK/refdiff.o" "${OBJS[@]}" "${WRAP[@]}" "${MP_LIBS[@]}" -lm \
     > "$WORK/out" 2>&1; then
  echo "FAIL baglama"; grep -E "error|undefined" "$WORK/out" | head -n 20; exit 1
fi
[ -n "${REFDIFF_KEEP:-}" ] && cp "$WORK/refdiff" "$REFDIFF_KEEP"

# run_refdiff <rapor> [REFDIFF_EXTRA]: surucuyu kosar; libmypaint'in stdout uyarilari ayri dosyaya gider.
run_refdiff() {
  env LD_LIBRARY_PATH="$MP_LIBDIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ${2:+REFDIFF_EXTRA=$2} \
    "$WORK/refdiff" "$1" > "$WORK/mp_stdout" 2> "$WORK/stderr"
}
run_refdiff "$WORK/report"
rc=$?
[ -n "${REFDIFF_OUT:-}" ] && cp "$WORK/report" "$REFDIFF_OUT"

if [ "${1:-}" = "--print" ]; then
  # Sebep atamasi (expected.txt uretimi). ncr satiri: bes sayisal etkenin her biri, digerleri notrlenip yalniz o
  # BIRAKILARAK ayri kosuda sinanir; o kosuda bolum hala exact degilse etken tek basina sapma uretir ve koda eklenir.
  #   A anti_aliasing=0   L opaque_linearize=0   M opaque_multiply=1   T dabs_per_second=0   P in:speed1,in:speed2
  # Bes etkenin hepsi notrlendiginde bolum exact degilse etken sinanmaz: e1n/e2i -> I, s200raw -> S, baska -> ? (aciklanmamis).
  # neu satiri ncr kodlarini alir, satiri ncr satirindan farkliysa X (libm) eklenir. ref satiri neu kodlarini alir,
  # feat'ten U (uygulanmayan ayar/girdi) ve R (uretec: offset_by_random, radius_by_random, tracking_noise, in:random).
  if [ "$rc" -ne 0 ]; then echo "FAIL surucu rc=$rc" >&2; head -n 10 "$WORK/stderr" >&2; exit "$rc"; fi
  declare -A EXTRA=([A]=anti_aliasing=0 [L]=opaque_linearize=0 [M]=opaque_multiply=1 [T]=dabs_per_second=0
                    [P]=in:speed1,in:speed2)
  all=""
  for k in A L M T P; do all="$all${all:+,}${EXTRA[$k]}"; done
  run_refdiff "$WORK/r_all" "$all" || { echo "FAIL surucu (hepsi notr)" >&2; exit 1; }
  for k in A L M T P; do
    others=""
    for j in A L M T P; do [ "$j" = "$k" ] || others="$others${others:+,}${EXTRA[$j]}"; done
    run_refdiff "$WORK/r_$k" "$others" || { echo "FAIL surucu (yalniz $k)" >&2; exit 1; }
  done
  grep -E '^(defaults|missing) ' "$WORK/report"
  awk '
    function bare(name) { return substr(name, index(name, ":") + 1) }
    FILENAME != ARGV[ARGC - 1] {
      if ($1 != "seg") next
      f = FILENAME; sub(/.*\/r_/, "", f)
      res[f, $2] = $6; next
    }
    $1 == "seg" { line[$2] = $0; order[++n] = $2; s = $6; sub(/^status=/, "", s); stat[$2] = s; feat[$2] = $10 }
    END {
      split("A L M T P", ks, " ")
      for (pass = 1; pass <= 3; pass++) {
        pre = pass == 1 ? "ncr:" : (pass == 2 ? "neu:" : "ref:")
        for (i = 1; i <= n; i++) {
          name = order[i]
          if (substr(name, 1, 4) != pre) continue
          b = bare(name); c = ""
          if (pre == "ref:") {
            c = code["neu:" b]
            fe = feat[name]; sub(/^feat=/, "", fe)
            m = split(fe, t, ","); u = 0; r = 0
            for (j = 1; j <= m; j++) {
              if (t[j] == "-" || t[j] ~ /^softness/) continue
              if (t[j] ~ /^(offset_by_random|radius_by_random|tracking_noise|in:random)$/) r = 1; else u = 1
            }
            if (u && index(c, "U") == 0) c = c "U"
            if (r && index(c, "R") == 0) c = c "R"
          } else if (pre == "neu:") {
            c = code["ncr:" b]
            nc = line["ncr:" b]; nn = line[name]
            sub(/^seg [^ ]* /, "", nc); sub(/^seg [^ ]* /, "", nn)
            if (nc != nn) c = c "X"
          } else if (res["all", name] != "status=exact") {
            if (b ~ /\/(e1n|e2i)$/) c = "I"; else if (b ~ /\/s200raw$/) c = "S"; else c = "?"
          } else {
            for (j = 1; j <= 5; j++) if (res[ks[j], name] != "status=exact") c = c ks[j]
          }
          code[name] = c
          if (stat[name] == "exact") continue
          split(line[name], a, " ")
          u2 = a[7]; sub(/^maxulp=/, "", u2); f2 = a[8]; sub(/^first=/, "", f2)
          printf "%s %s %s %s %s\n", name, stat[name], u2, f2, (c == "" ? "?" : c)
        }
      }
    }' "$WORK/r_all" "$WORK/r_A" "$WORK/r_L" "$WORK/r_M" "$WORK/r_T" "$WORK/r_P" "$WORK/report"
  grep '^total ' "$WORK/report" | sed 's/^/# /'
  cat "$WORK/stderr" >&2
  exit 0
fi

fail=0
if [ "$rc" -ne 0 ]; then fail=1; echo "FAIL surucu rc=$rc"; head -n 10 "$WORK/stderr"; fi
if [ -s "$WORK/stderr" ]; then fail=1; echo "FAIL beklenmeyen stderr:"; head -n 5 "$WORK/stderr"; fi
total="$(grep '^total ' "$WORK/report")"
if ! echo "$total" | grep -Eq ' truncated=0 ref_overflow=0$'; then fail=1; echo "FAIL total satiri: $total"; fi

# Rapor ile beklenen listenin karsilastirmasi (awk: once beklenen, sonra rapor). Beklenen satir:
#   <seg adi> <status> <maxulp siniri> <first> <sebep kodlari>   (kodlar belgedir; kapi ilk dort alani denetler)
if ! awk '
  FNR == NR {
    if ($0 ~ /^[[:space:]]*#/ || NF == 0) next   # yorum yalniz satir basinda (firca adlarinda # var)
    if ($1 == "defaults" || $1 == "missing") { want[$1 " " $2] = 1; next }
    st[$1] = $2; ub[$1] = $3 + 0; fi[$1] = $4; next
  }
  $1 == "defaults" || $1 == "missing" {
    k = $1 " " $2
    if (!(k in want)) { print "FAIL yeni tablo farki: " $0; bad = 1 } else seen[k] = 1
    next
  }
  $1 == "seg" {
    name = $2; s = $6; sub(/^status=/, "", s); u = $7; sub(/^maxulp=/, "", u); f = $8; sub(/^first=/, "", f)
    if (s == "exact") {
      if (name in st) { print "FAIL bayat beklenen satir (artik exact): " name; bad = 1; seen[name] = 1 }
      next
    }
    if (!(name in st)) { print "FAIL listede olmayan sapma: " $0; bad = 1; next }
    seen[name] = 1
    if (st[name] != s || fi[name] != f || u + 0 > ub[name]) {
      print "FAIL sapma belgeden farkli: " $0 "  (beklenen " st[name] " " ub[name] " " fi[name] ")"; bad = 1
    }
    next
  }
  END {
    for (k in st) if (!(k in seen)) { print "FAIL bayat beklenen satir (raporda yok): " k; bad = 1 }
    for (k in want) if (!(k in seen)) { print "FAIL bayat tablo satiri (raporda yok): " k; bad = 1 }
    exit bad
  }' tests/refdiff/expected.txt "$WORK/report"; then
  fail=1
fi

echo "refdiff: libmypaint $MPV; ${total#total }"
awk '$1 == "seg" { split($2, m, ":"); split($6, a, "="); k[m[1]] = 1; n[m[1] " " a[2]]++ }
  END { for (x in k) printf "refdiff %s: exact=%d ulp=%d diverge=%d\n", x, n[x " exact"], n[x " ulp"], n[x " diverge"] }' \
  "$WORK/report" | sort
echo "refdiff_tests: fail=$fail"
[ "$fail" -eq 0 ]
