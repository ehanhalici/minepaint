#!/usr/bin/env bash
# tests/proofs/run.sh: bit-kesin C model denetimi (CBMC) ile makinece ispatlar.
#
# ATS tip denetleyicisi kayan nokta degerlerini ve elle yazilmis C'yi bilmez; bu kapi o olgulari CBMC ile (IEEE-754
# binary32/binary64 bit-kesin, en yakina yuvarlama; C anlami) ispatlar. Her ispat:
#   * patsopt'un URETTIGI C uzerindedir (uygulamanin derlemesiyle ayni patsopt bayraklari
#     `--debug --debug2`, ayni C sistem bayraklari cmake/c_sysflags.txt; ozel C on eki YOKTUR: imzali int islemleri
#     bounded_int.hats uzerinden prelude `atspre_g0int_*_int32` olur). src/ altinda elle yazilmis C yoktur.
#     Ayna (elle yeniden yazilmis kopya) yoktur.
#   * girdiler CBMC'nin belirlenimsiz degerleridir (tum bit desenleri); yalniz ATS tipinin degismezi (MP_ASSUME_TYPE)
#     ve adi konmus dis sozlesme (MP_ASSUME_EXTERNAL) varsayilir;
#   * her zaman --unwinding-assertions ile kosar (dongu siniri yetmezse ispat BASARISIZ, "sinirli" sessizce olmaz);
#   * bir kez de -DMP_VACUITY ile kosar: varsayimlar altinda govdenin sonu erisilebilir olmali (celiskili varsayim
#     ispati bos yere gecirmesin);
#   * govdesiz islev yoktur: CBMC govdesiz cagriyi BASARISIZ ozellik sayar; her dis islev (libc, Xlib, libm) kosum
#     takiminda SOZLESMESIYLE modellenir (on kosul iddia, sonuc belirlenimsiz) ya da CBMC'nin kendi modelidir.
# Oz-sinama (her kosuda once): bilerek yanlis ozellik, bos varsayim ve tanimsiz float->int donusumu BASARISIZ
# raporlanmali; raporlanmazsa kapi kirmizidir.
#
# Kullanim (nix-shell icinde; PATSHOME ve cbmc gerekir): bash tests/proofs/run.sh [--selftest] [--only AD-ONEKI] [--keep]
# PROOF_MODEL=LLP64 (nix-shell windows.nix): ayni ispatlar Windows'un veri modeliyle (long 32 bit); POSIX, X11 ve Wayland haric.
# Cikti: ispat basina `PASS|FAIL <ad> (<sn>): <ozellik>`, sonunda `proofs: total=N fail=K`.
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS: cmake/c_sysflags.txt (tek liste; -D... ve `-include X` ciftleri)
PD="$ROOT/tests/proofs"

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi
if ! command -v cbmc > /dev/null 2>&1; then
  echo "HATA: cbmc yok (shell.nix'te; nix-shell icinde calistirin)" >&2
  exit 1
fi

SELFTEST_ONLY=0
ONLY=""
KEEP=0
while [ $# -gt 0 ]; do
  case "$1" in
    --selftest) SELFTEST_ONLY=1 ;;
    --only) shift; ONLY="${1:-}" ;;
    --keep) KEEP=1 ;;
    *) echo "HATA: bilinmeyen secenek $1" >&2; exit 2 ;;
  esac
  shift
done

WORK="$(mktemp -d "${PROOF_TMP:-${TMPDIR:-/tmp}}/minepaint-proofs.XXXXXX")"
if [ "$KEEP" -eq 1 ]; then echo "proofs: calisma dizini $WORK (silinmez)"; else trap 'rm -rf "$WORK"' EXIT; fi
T0=$(date +%s)

# Ispatlarin dayandigi ATS birimleri: C'leri uygulamanin derlemesiyle ayni patsopt bayraklariyla uretilir.
UNITS=(src/sys/nzfloat.dats src/sys/fmath.dats src/draw_engine/color.dats src/draw_engine/mapping.dats src/draw_engine/brush.dats
       src/canvas/dab_pure.dats src/canvas/view_pure.dats src/canvas/stroke_pure.dats src/canvas/tile_pure.dats src/win_x11/xi2_pure.dats
       src/ui/layout.dats src/canvas/canvas.dats src/ui/session.dats src/ui/widgets.dats src/ui/state.dats src/ui/palette.dats
       src/ui/slider_id.dats src/ui/sidebar_state.dats src/brushes/catalog.dats src/effect/need.dats
       src/win_x11/xi2.dats src/win_x11/xi2_axis.dats src/win_x11/xlib_copy.dats src/sys/ret.dats src/sys/libc.dats src/sys/ascii_ci.dats
       src/win/win_event_pure.dats src/win_x11/x11_events.dats src/win_x11/x11_window.dats src/win_x11/xlib_ret.dats
       src/window/input.dats src/window/step_pure.dats src/ui/ui_scale.dats
       src/draw_engine/setting_id.dats src/draw_engine/state_id.dats
       src/win_x11/visual_box.dats src/surf_gl_x11/surf_gl_x11.dats src/canvas/history_pure.dats src/canvas/mark_pure.dats
       src/gfx_cpu/dab_kern_pure.dats src/gfx_cpu/patch_kern_pure.dats src/gfx_cpu/frame_pure.dats src/gfx_cpu/raster_pure.dats
       src/win_wl/wire_pure.dats src/win_wl/obj_pure.dats src/win_wl/req_pure.dats src/win_wl/keymap_pure.dats src/win_wl/event_pure.dats src/win_wl/evq_pure.dats
       src/win_wl/scale_pure.dats src/win_wl/handler_pure.dats src/win_wl/open_pure.dats src/win_wl/present_pure.dats src/win_wl/wl_pure.dats
       src/win_wl/link_pure.dats src/win_wl/sock_pure.dats src/surf_cpu_wl/slots_pure.dats
       src/surf_cpu_win32/gdi_pure.dats src/surf_cpu_win32/gdi_send.dats
       src/win_win32/msg_pure.dats src/win_win32/w32_pure.dats src/win_win32/pen_pure.dats src/win_win32/event_pure.dats src/win_win32/evq_pure.dats src/win_win32/open_pure.dats
       src/win_wl/gpu_pure.dats src/surf_gl_wl/gpu_line_pure.dats src/os_posix/os_pure.dats src/sys/text_io.dats src/sys/stdio.dats src/os_posix/os_files.dats
       src/os_win/os_win_pure.dats src/os_win/os_clock.dats src/os_win/os_files.dats src/os_win/os_log.dats
       src/gfx_dx/vert_pure.dats src/gfx_dx/patch_pure.dats src/gfx_dx/fate_pure.dats)
INCLUDES=("${MP_IATS[@]}")   # scripts/cflags.sh
gen_unit() {
  local d="$1" b
  b="$(echo "$d" | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
  if ! patsopt --debug --debug2 "${INCLUDES[@]}" -o "$WORK/${b}_dats.c" -d "$d" > "$WORK/$b.patsopt" 2>&1; then
    echo "FAIL $d: patsopt"; head -n 15 "$WORK/$b.patsopt"; return 1
  fi
  printf '#include "mp_sys.h"\n#include "%s_dats.c"\n' "$b" > "$WORK/u_${b}.c"
}
for u in "${UNITS[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge "${PROOF_JOBS:-2}" ]; do wait -n 2> /dev/null || true; done
  gen_unit "$u" &
done
gen_fail=0
for j in $(jobs -p); do wait "$j" || gen_fail=1; done
[ "$gen_fail" -eq 0 ] || { echo "proofs: total=0 fail=1 (C uretimi)"; exit 1; }
python3 "$PD/gen_names.py" "$WORK" "$ROOT" "${UNITS[@]}" || { echo "proofs: total=0 fail=1 (ad tablosu)"; exit 1; }

# Uygulamanin C on islemcisi bayraklari (CMakeLists.txt / scripts/check_tailcall.py ile ayni -I/-D).
# CBMC 6.9 `-include/--include X` bayragini calistirmaz (dosya yolu sayar): cmake/c_sysflags.txt'nin `-include X`
# ciftleri $WORK/mp_sys.h icinde `#include <X>` olur; proof.h ve uretilen birim sarmalayicilari (u_*.c) onu ilk satirda
# alir (uygulamadaki `-include` ile ayni sira/etki). -D'ler aynen gecer.
# X11/GL baslik dizinleri derleyici sarmalayicisinin -isystem listesinden (X11/ ya da GL/ altdizini olanlar) alinir.
: > "$WORK/mp_sys.h"
MP_SYSFLAGS_CBMC=()
for ((i = 0; i < ${#MP_SYSFLAGS[@]}; i++)); do
  if [ "${MP_SYSFLAGS[$i]}" = "-include" ]; then
    i=$((i + 1)); printf '#include <%s>\n' "${MP_SYSFLAGS[$i]}" >> "$WORK/mp_sys.h"
  elif [[ "${MP_SYSFLAGS[$i]}" == -m* || "${MP_SYSFLAGS[$i]}" == -f* ]]; then
    # kod uretimi bayraklari (-mfma, -ffp-contract=off) CBMC'de yoktur; CBMC fma'yi kendi bit-kesin modeliyle cozer,
    # kaynastirma yapmaz (her islem ayri yuvarlanir: -ffp-contract=off ile ayni anlam)
    continue
  else
    MP_SYSFLAGS_CBMC+=("${MP_SYSFLAGS[$i]}")
  fi
done
for d in $(printf '%s\n' ${NIX_CFLAGS_COMPILE:-} | sed -n '/^\/nix\/store/p' | sort -u); do
  if [ -d "$d/X11" ] || [ -d "$d/GL" ]; then MP_SYSFLAGS_CBMC+=(-I "$d"); fi
done
# PROOF_MODEL=LLP64: Windows veri modeli (long 32 bit, size_t ve isaretci 64 bit). ATS calisma zamani, uygulamanin Windows
# derlemesindeki duzeltilmis kopyadandir (windows.nix MINEPAINT_ATS_LLP64); on islemcinin size_t'si de o modele cevrilir.
RUNTIME="$PATSHOME/ccomp/runtime" MODEL=()
case "${PROOF_MODEL:-LP64}" in
  LP64) ;;
  LLP64)
    [ -d "${MINEPAINT_ATS_LLP64:-}" ] || { echo "HATA: PROOF_MODEL=LLP64 icin MINEPAINT_ATS_LLP64 gerekir (nix-shell windows.nix)" >&2; exit 1; }
    RUNTIME="$MINEPAINT_ATS_LLP64"
    MODEL=(--LLP64)
    # CBMC her dosyayi, kendi memcpy / memset / strlen govdelerini de, `gcc -E` ile on isler. Linux basliklari 64 bitlik turleri
    # `long` yazar; bu modelde 32 bit olurlar. Turlerin kaynagi (bits/types.h, stdint.h) gecici kopyada `long long`a cevrilir ve
    # size_t ile ptrdiff_t on islemciye verilir; model.c genislikleri ve memcpy'nin govdesini her kosuda sinar.
    mkdir -p "$WORK/llp/bin" "$WORK/llp/inc/bits"
    for h in bits/types.h stdint.h; do
      src="$(printf '#include <%s>\n' "$h" | gcc -E -ffreestanding -x c - 2> /dev/null | sed -n "s|^# 1 \"\(/[^\"]*/include/$h\)\".*|\1|p" | grep -v '/lib/gcc/' | head -1)"
      [ -n "$src" ] || src="$(printf '#include <stdlib.h>\n#include <inttypes.h>\n' | gcc -E -x c - | sed -n "s|^# 1 \"\(/[^\"]*/include/$h\)\".*|\1|p" | grep -v '/lib/gcc/' | head -1)"
      [ -n "$src" ] || { echo "HATA: LLP64: $h bulunamadi" >&2; exit 1; }
      sed -E 's/(long )?long int/long long int/g; s/## (U?)L$/## \1LL/' "$src" > "$WORK/llp/inc/$h"
    done
    printf '#!%s\nexec "%s" -U__SIZE_TYPE__ "-D__SIZE_TYPE__=unsigned long long" -U__PTRDIFF_TYPE__ "-D__PTRDIFF_TYPE__=long long" -isystem "%s" "$@"\n' \
      "$(command -v bash)" "$(command -v gcc)" "$WORK/llp/inc" > "$WORK/llp/bin/gcc"
    chmod +x "$WORK/llp/bin/gcc"
    export PATH="$WORK/llp/bin:$PATH"
    cat > "$WORK/llp/model.c" <<'MODEL'
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <inttypes.h>
#include <unistd.h>
int nondet_int(void);
int main(void) {
  int a = nondet_int(), b = 0;
  memcpy(&b, &a, sizeof b);
  __CPROVER_assert(a == b, "memcpy govdeli");
  __CPROVER_assert(sizeof(long) == 4 && sizeof(size_t) == 8 && sizeof(ptrdiff_t) == 8 && sizeof(void *) == 8, "LLP64");
  __CPROVER_assert(sizeof(int64_t) == 8 && sizeof(uint64_t) == 8 && sizeof(intptr_t) == 8 && sizeof(uintptr_t) == 8, "stdint");
  return 0;
}
MODEL
    cbmc --LLP64 "$WORK/llp/model.c" > "$WORK/llp/model.log" 2>&1 || { echo "HATA: LLP64 veri modeli kurulamadi" >&2; tail -20 "$WORK/llp/model.log" >&2; exit 1; } ;;
  *) echo "HATA: PROOF_MODEL LP64 ya da LLP64" >&2; exit 2 ;;
esac
CPP=(-I "$WORK" -I "$PD" -I src -I src/draw_engine -I "$PATSHOME" -I "$RUNTIME" "${MODEL[@]+"${MODEL[@]}"}"
     "${MP_SYSFLAGS_CBMC[@]}")
# Varsayilan denetimler (her ispatta; manifestte `-no:<bayrak>` ile gerekceli kaldirilabilir, --unwinding-assertions
# kaldirilamaz). --float-overflow-check / --nan-check varsayilan degildir: IEEE +-inf/NaN tanimli davranistir ve
# NzF siniflari NaN'i kabul eder; float ozellikleri ACIK iddialarla yazilir.
BASE=(--bounds-check --pointer-check --pointer-overflow-check --pointer-primitive-check --signed-overflow-check
      --unsigned-overflow-check --conversion-check --undefined-shift-check --div-by-zero-check
      --float-div-by-zero-check --unwinding-assertions)

# Manifest: ad | kosum dosyasi | giris islevi | ek birimler (virgulle, src/... .dats) | ek bayraklar | ozellik.
# Ozellik metni rapora aynen yazilir (sinirli ispatta sinir metinde).
# PROOF_MANIFEST: kesif icin baska manifest dosyasi; PROOF_EXTRA: yalniz ispat kosusuna eklenen cbmc bayraklari (or. cozucu secimi
# --bitwuzla, --sat-solver cadical; cozucu ikilisi PATH'te olmali). Varsayilan kosuda ikisi de bos.
MANIFEST="${PROOF_MANIFEST:-$PD/proofs.list}"

run_one() {
  # $1 = manifest satiri; $2 = kip (proof|vacuity|expect-fail)
  local line="$1" mode="$2"
  local name harness entry units flags prop
  IFS='|' read -r name harness entry units flags prop <<< "$line"
  name="$(echo "$name" | xargs)"; harness="$(echo "$harness" | xargs)"; entry="$(echo "$entry" | xargs)"
  units="$(echo "$units" | xargs)"; flags="$(echo "$flags" | xargs)"
  prop="$(echo "$prop" | sed 's/^ *//; s/ *$//')"
  local files=("$PD/$harness") u b
  if [ -n "$units" ]; then
    IFS=',' read -r -a ul <<< "$units"
    for u in "${ul[@]}"; do
      b="$(echo "$u" | xargs | sed 's|^src/||; s|/|_|g; s|\.dats$||')"
      files+=("$WORK/u_${b}.c")
    done
  fi
  local opts=() f drop=() keep
  for f in $flags; do
    case "$f" in
      -no:--unwinding-assertions) echo "FAIL $name: --unwinding-assertions kaldirilamaz"; return 1 ;;
      -no:*) drop+=("${f#-no:}") ;;
      *) opts+=("$f") ;;
    esac
  done
  local checks=()
  for f in "${BASE[@]}"; do
    keep=1
    for b in "${drop[@]+"${drop[@]}"}"; do [ "$f" = "$b" ] && keep=0; done
    [ "$keep" -eq 1 ] && checks+=("$f")
  done
  local out="$WORK/$name.$mode.out" t1 t2 rc
  t1=$(date +%s.%N)
  if [ "$mode" = vacuity ]; then
    ( ulimit -v "$PROOF_MEM_KB"; exec timeout "${PROOF_TIMEOUT:-600}" cbmc "${files[@]}" "${CPP[@]}" -D MP_VACUITY --function "$entry" --no-standard-checks \
      "${opts[@]+"${opts[@]}"}" ) > "$out" 2>&1
  else
    ( ulimit -v "$PROOF_MEM_KB"; exec timeout "${PROOF_TIMEOUT:-600}" cbmc "${files[@]}" "${CPP[@]}" --function "$entry" "${checks[@]}" "${opts[@]+"${opts[@]}"}" ${PROOF_TRACE:+--trace} ${PROOF_EXTRA:-} ) > "$out" 2>&1
  fi
  rc=$?
  t2=$(date +%s.%N)
  local dt
  dt=$(awk -v a="$t1" -v b="$t2" 'BEGIN { printf "%.1fs", b - a }')
  # Govdesiz islev: CBMC bunu ozellik basarisizligi sayar; ayrica burada da ad olarak raporlanir.
  local bad
  bad="$(sed -n 's/.*no body for \(callee\|function\) \([A-Za-z_0-9]*\).*/\2/p' "$out" | sort -u | tr '\n' ' ')"
  case "$mode" in
    proof)
      if [ "$rc" -eq 0 ] && grep -q '^VERIFICATION SUCCESSFUL' "$out" && [ -z "$bad" ] \
         && grep -q "^\*\* 0 of [1-9][0-9]* failed" "$out"; then
        echo "PASS $name ($dt): $prop"
        return 0
      fi
      echo "FAIL $name ($dt, cbmc rc=$rc${bad:+, govdesiz:$bad}): $prop"
      grep -E 'FAILURE|ERROR|error:|PARSING|CONVERSION ERROR|no body' "$out" | head -n 25 | sed 's/^/    /'
      return 1 ;;
    vacuity)
      if [ "$rc" -eq 10 ] && grep -q 'vacuity: end reachable: FAILURE' "$out"; then
        return 0
      fi
      echo "FAIL $name (bos varsayim: govde sonu erisilemez ya da kosu hatasi, cbmc rc=$rc): $prop"
      grep -E 'ERROR|error:|PARSING' "$out" | head -n 10 | sed 's/^/    /'
      return 1 ;;
    expect-fail)
      # Beklenen basarisizlik turu (FAILURE satirinda): oz-sinama yanlis nedenle "gecmesin".
      if [ "$rc" -eq 10 ] && grep -q '^VERIFICATION FAILED' "$out" \
         && grep -E ': FAILURE$' "$out" | grep -qE "$EXPECT"; then
        echo "PASS selftest $name ($dt): yanlis ozellik BASARISIZ raporlandi: $prop"
        return 0
      fi
      echo "FAIL selftest $name (cbmc rc=$rc): yanlis ozellik raporlanmadi: $prop"
      return 1 ;;
  esac
}
# Paralel: run_one bu kabugun alt kabuklarinda (diziler miras kalir), es zamanli en cok PROOF_JOBS is.
# Bellek tavani: bit-kesin float ispatlari surec basina GB'lar tutar; sinirsiz paralellik makineyi dusurur.
# PROOF_JOBS (varsayilan 2) es zamanli is sayisi, PROOF_MEM_KB (varsayilan 6 GB) her cbmc surecinin sanal bellek
# tavanidir: tavana carpan ispat makineyi degil kendini dusurur ve BASARISIZ raporlanir.
NPROC="${PROOF_JOBS:-2}"
PROOF_MEM_KB="${PROOF_MEM_KB:-6291456}"
launch() {
  local line="$1" mode="$2" idx="$3"
  while [ "$(jobs -rp | wc -l)" -ge "$NPROC" ]; do wait -n 2> /dev/null || true; done
  ( if run_one "$line" "$mode" > "$WORK/r.$idx.txt" 2>&1; then echo "ok $mode" >> "$WORK/r.$idx.txt.st"
    else echo "fail $mode" >> "$WORK/r.$idx.txt.st"; fi ) &
}

# Oz-sinama satirlari (bilerek yanlis): BASARISIZ raporlanmali.
SELF=(
  "self.false_postcondition|selftest.c|p_false_post||| posf_floor alt siniri 0 (FL_0; tip n > 0 ister) ile NzF(1) iddiasi YANLIS olmali"
  "self.float_to_int_ub|selftest.c|p_bad_conversion||| korumasiz (int)x tanimsiz donusumu --conversion-check ile yakalanmali"
  "self.unwinding|selftest.c|p_short_unwind||--unwind 3| yetersiz dongu siniri --unwinding-assertions ile yakalanmali"
)
SELF_EXPECT=("YANLIS: posf_floor" "overflow on float to signed integer|type conversion" "unwinding assertion")
SELF_VAC="self.vacuous|selftest.c|p_vacuous||| celiskili varsayim bosluk denetiminde yakalanmali"

idx=0
for l in "${SELF[@]}"; do EXPECT="${SELF_EXPECT[$idx]}" launch "$l" expect-fail "s$idx"; idx=$((idx + 1)); done
# Bos varsayim oz-sinamasi: vacuity kosusu BASARISIZ olmali (yani run_one vacuity 1 donmeli).
while [ "$(jobs -rp | wc -l)" -ge "$NPROC" ]; do wait -n 2> /dev/null || true; done
( if run_one "$SELF_VAC" vacuity > "$WORK/r.sv.txt" 2>&1; then
    echo "FAIL selftest self.vacuous: celiskili varsayim yakalanmadi" > "$WORK/r.sv.txt"; echo "fail x" > "$WORK/r.sv.txt.st"
  else
    echo "PASS selftest self.vacuous: celiskili varsayim bosluk denetiminde yakalandi" > "$WORK/r.sv.txt"; echo "ok x" > "$WORK/r.sv.txt.st"
  fi ) &

n=0
if [ "$SELFTEST_ONLY" -eq 0 ]; then
  while IFS= read -r line; do
    case "$line" in ''|'#'*) continue ;; esac
    nm="$(echo "$line" | cut -d'|' -f1 | xargs)"
    # LLP64 kosusunda POSIX ve X11/Wayland arka uclari yoktur: onlar Windows'ta derlenmez.
    if [ "${PROOF_MODEL:-LP64}" = LLP64 ]; then case "$nm" in wl.*|x11.*|os.*|gfx_gl.*) continue ;; esac; fi
    if [ -n "$ONLY" ]; then case "$nm" in "$ONLY"*) ;; *) continue ;; esac; fi
    launch "$line" proof "p$n"
    launch "$line" vacuity "v$n"
    n=$((n + 1))
  done < "$MANIFEST"
fi
wait

fail=0
for f in "$WORK"/r.s*.txt; do cat "$f"; grep -q '^ok' "$f.st" 2> /dev/null || fail=$((fail + 1)); done
selfail=$fail
for ((i = 0; i < n; i++)); do
  cat "$WORK/r.p$i.txt"
  grep -q '^ok' "$WORK/r.p$i.txt.st" 2> /dev/null || fail=$((fail + 1))
  if ! grep -q '^ok' "$WORK/r.v$i.txt.st" 2> /dev/null; then cat "$WORK/r.v$i.txt"; fail=$((fail + 1)); fi
done
T1=$(date +%s)
if [ "$selfail" -ne 0 ]; then echo "proofs: oz-sinama BASARISIZ ($selfail)"; fi
echo "proofs: total=$n fail=$fail selftest=$(( ${#SELF[@]} + 1 )) time=$((T1 - T0))s"
[ "$fail" -eq 0 ]
