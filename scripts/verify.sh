#!/usr/bin/env bash
# Statik tip denetimi + build kapisi.
# Kullanim: scripts/verify.sh [--no-build]

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS: cmake/c_sysflags.txt (tek liste)

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
TC_LOG="$(mktemp)"
trap 'rm -f "$TC_LOG"' EXIT

fail=0
total=0

check_file() {
  local mode="$1" file="$2"
  total=$((total + 1))
  if ! patsopt -tc "${INCLUDES[@]}" "$mode" "$file" > "$TC_LOG" 2>&1; then
    fail=$((fail + 1))
    echo "FAIL $file"
    head -n 20 "$TC_LOG"
  fi
}

while IFS= read -r f; do check_file -s "$f"; done < <(find src -name '*.sats' | sort)
while IFS= read -r f; do check_file -d "$f"; done < <(find src -name '*.dats' | sort)


# .hats dosyalari tek basina da tip denetiminden gecmeli (include edenlerin ortak on ekiyle).
check_hats() {
  local h="$1" wrapper
  if head -n 5 "$h" | grep -q '^// fragment:'; then return 0; fi
  wrapper="$(mktemp --suffix=.dats)"
  {
    echo '#include "share/atspre_define.hats"'
    echo '#include "share/atspre_staload.hats"'
    echo '#include "draw_engine/minepaint_types.hats"'
    echo '#include "sys/airlock.hats"'
    echo "#include \"$ROOT/$h\""
  } > "$wrapper"
  total=$((total + 1))
  if ! patsopt -tc "${INCLUDES[@]}" -d "$wrapper" > "$TC_LOG" 2>&1; then
    fail=$((fail + 1))
    echo "FAIL $h (tek basina)"
    head -n 20 "$TC_LOG"
  fi
  rm -f "$wrapper"
}
while IFS= read -r f; do check_hats "$f"; done < <(find src -name '*.hats' | sort)

# G30 elle yazilmis C -Werror (+ -Wconversion -Wsign-conversion -Wfloat-conversion): cprelude.h ve ice aldigi .cats,
# (cmake/hand_c_probe.c sondasi) ve memalloc.c, uygulama bayraklariyla (CMakeLists.txt ile ayni).
if command -v clang > /dev/null 2>&1; then
  HAND_C_FLAGS=(-std=gnu99 -Wall -Wextra -Wshadow -pedantic -Werror -Wconversion -Wsign-conversion -Wfloat-conversion
                -U_FORTIFY_SOURCE -O0 -g -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime"
                "${MP_SYSFLAGS[@]}" -include src/sys/cprelude.h -DATS_MEMALLOC_USER)
  for c in cmake/hand_c_probe.c src/sys/memalloc.c; do
    total=$((total + 1))
    if ! clang "${HAND_C_FLAGS[@]}" -c -o /dev/null "$c" > "$TC_LOG" 2>&1; then
      fail=$((fail + 1)); echo "FAIL $c (elle yazilmis C, -Werror)"; head -n 20 "$TC_LOG"
    fi
  done
fi

# Kural kapisi (.agents/skills/ats2-safety-guarantees/SKILL.md G01..G30 + eski R1..R19): yasakli simgeler,
# assume sahipleri, praxi yeri, metriksiz ozyineleme, kacis yapilari, sinir listeleri. Rapor kipindeki kurallar
# `[rapor]` ile yazilir ve sonucu etkilemez; VERIFY_STRICT=1 her kapiyi --strict ile kosar.
STRICT_FLAG=()
if [ "${VERIFY_STRICT:-0}" = "1" ]; then STRICT_FLAG=(--strict); fi
run_gate() {
  local name="$1"; shift
  total=$((total + 1))
  if ! "$@"; then
    fail=$((fail + 1)); echo "FAIL $name"
  fi
}
run_gate "kural kapisi (scripts/check_rules.py)" python3 scripts/check_rules.py "${STRICT_FLAG[@]}"
# G24 modul sinirlari (M001..M004) + G21 ham dis dunya yuzleri (M005, yalniz kuculen ice alici tablosu),
# etki koku / tek acilis (M006), saf cekirdek (M007: draw_engine/brushes/effect kabuk/etki yuzu ve *_IO kaniti yok) ve
# kabuk modulu icinde saf/kabuk ayrimi (M008: canvas *_pure ve ui; GL kabugunda aritmetik yok).
run_gate "modul kapisi (scripts/check_modules.py)" python3 scripts/check_modules.py "${STRICT_FLAG[@]}"
# G19 AST ikinci gorusu: patsopt --jsonize-2 ile regex kapisinin kacirdigini (gate=MISSED) yakalar.
run_gate "AST kapisi (scripts/check_ast.py)" python3 scripts/check_ast.py "${STRICT_FLAG[@]}"
# G18 C baglama imzalari (clang JSON AST).
if command -v clang > /dev/null 2>&1; then
  run_gate "C baglama kapisi (scripts/check_c_bindings.py)" python3 scripts/check_c_bindings.py "${STRICT_FLAG[@]}"
fi
# G12 (C tarafi): uretilen C'nin cagri grafiginde cevrim kalmamali (patsopt kuyruk cagrilarini goto'ya cevirmeli).
if command -v clang > /dev/null 2>&1; then
  run_gate "kuyruk-cagri kapisi (scripts/check_tailcall.py)" python3 scripts/check_tailcall.py
fi

# G27 negatif tip testleri + G13/G20 calisma zamani durma testleri.
run_gate "negatif testler (scripts/negative_tests.sh)" bash scripts/negative_tests.sh
# G25 ayirici testleri: uygulama ile ayni ayirici ve bayraklarla (ATS_MEMALLOC_USER).
run_gate "ayirici testleri (tests/alloc/run.sh)" bash tests/alloc/run.sh
# Firca motoru altin testi: saf motor + katalog + sys, GL/X11 kutuphanesiz kaydedici surucu; dab izi altin SHA-256
# ile bayt bayt ayni, firca arenasi birakilinca 0 canli blok.
run_gate "motor altin testi (tests/engine/run.sh)" bash tests/engine/run.sh
# Canvas GL iz testi: gercek canvas (saf dosyalar + GL kabugu) + motor, kaydedici GL (libGL yok); GL izi altin SHA-256
# ile bayt bayt ayni, 0 canli blok; hareket basina dab tavani (MAX_DABS_PER_MOTION) kesme spesifikasyonu.
run_gate "canvas GL iz testi (tests/canvas/run.sh)" bash tests/canvas/run.sh
# ui testleri: kenar cubugu GL izi (tum ui birimleri + ortak kaydedici GL, libGL/canvas yok; refactor oncesi agacin
# iziyle bayt bayt ayni altin SHA-256, 0 canli blok) ve GL'siz yerlesim testi (yorumlayici baglanmaz; isabet <-> cizim).
run_gate "ui testleri (tests/ui/run.sh)" bash tests/ui/run.sh
# Olay dongusunun saf adimi: basliksiz altin test (X/GL/canvas/yorumlayici baglanmaz; cozulmus olay ve yanit dizisi
# -> plan izi tests/app/golden.txt ile bayt bayt ayni, 0 canli blok).
run_gate "uygulama adimi testi (tests/app/run.sh)" bash tests/app/run.sh
# XI2 kalem yolu: gercek xi2/xi2_axis/input + sahte libX11/libXi (X sunucusu gerekmez).
run_gate "XI2 kosum takimi (scripts/xi2_tests.sh)" bash scripts/xi2_tests.sh
# Makinece ispatlar (CBMC, bit-kesin IEEE-754 + C anlami): NzF kurucularinin son kosullari ve FLit tablosu, kanitli int
# ilkelleri, elle yazilmis C'nin bellek guvenligi/UB yoklugu, saf cekirdegin float cekirdekleri; once oz-sinama (yanlis
# ozellik BASARISIZ raporlanmali). cbmc shell.nix'tedir; yoksa gorunur ATLANDI satiri, VERIFY_STRICT=1 iken hata.
# Bellek-agir oldugu icin yalniz VERIFY_PROOFS=1 ile kosar (tests/proofs/run.sh: PROOF_JOBS, PROOF_MEM_KB tavanlari).
if [ "${VERIFY_PROOFS:-0}" != "1" ]; then
  echo "ATLANDI makine ispatlari (tests/proofs/run.sh): VERIFY_PROOFS=1 degil"
elif command -v cbmc > /dev/null 2>&1; then
  run_gate "makine ispatlari (tests/proofs/run.sh)" bash tests/proofs/run.sh
elif [ "${VERIFY_STRICT:-0}" = "1" ]; then
  total=$((total + 1)); fail=$((fail + 1)); echo "FAIL makine ispatlari: cbmc PATH'te yok (VERIFY_STRICT=1)"
else
  echo "ATLANDI makine ispatlari (tests/proofs/run.sh): cbmc PATH'te yok (shell.nix'te; VERIFY_STRICT=1 ile hata)"
fi
# Kapi oz-sinamalari: her dedektor kendi fiksturunde ates etmeli; paranoyak kabul tablosunda bayat satir olmamali.
run_gate "kural kapisi oz-sinamasi" python3 scripts/check_rules.py --selftest
run_gate "modul kapisi oz-sinamasi" python3 scripts/check_modules.py --selftest
run_gate "AST kapisi oz-sinamasi" python3 scripts/check_ast.py --selftest
run_gate "kuyruk-cagri kapisi oz-sinamasi" python3 scripts/check_tailcall.py --selftest
run_gate "C baglama kapisi oz-sinamasi" python3 scripts/check_c_bindings.py --selftest
run_gate "paranoyak denetci oz-sinamasi" python3 scripts/check_paranoid.py --selftest
run_gate "paranoyak kabul tablosu (bayat satir yok)" python3 scripts/check_paranoid.py --kabul-ozet

# G29 paranoyak denetci: ENGELLEYICI DEGIL, tek ozet satiri yazar (ayrinti: check_paranoid.py --ozet / --all).
# MINEPAINT_PARANOID_STRICT=1 iken {acik} bulgu ve PX39/PX42 kapiyi dusurur.
if [ "${MINEPAINT_PARANOID_STRICT:-0}" = "1" ]; then
  run_gate "paranoyak denetci (scripts/check_paranoid.py, MINEPAINT_PARANOID_STRICT=1)" python3 scripts/check_paranoid.py --tek-satir
else
  python3 scripts/check_paranoid.py --tek-satir || true
fi

echo "patsopt -tc + kapilar: total=$total fail=$fail"
if [ "$fail" -ne 0 ]; then
  exit 1
fi

if [ "${1:-}" = "--no-build" ]; then
  exit 0
fi

BUILD_DIR="${BUILD_DIR:-build-verify}"
cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Debug > /dev/null || exit 1
# Bellek: paralel derleme tavani (MP_BUILD_JOBS, varsayilan 8).
cmake --build "$BUILD_DIR" -j"${MP_BUILD_JOBS:-8}" || exit 1
# Uctan uca duman testi (bassiz X): Xvfb ve xdotool PATH'te ise kosar, yoksa betik kendisi atlar.
bash scripts/app_smoke.sh "$BUILD_DIR/minepaint" || exit 1
# Oturum G/C hata enjeksiyonu (LD_PRELOAD shim, gercek ikili; Xvfb/xdotool yoksa atlar).
bash scripts/fault_tests.sh "$BUILD_DIR/minepaint" || exit 1
echo "verify: OK"
