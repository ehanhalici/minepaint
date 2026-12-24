#!/usr/bin/env bash
# Statik tip denetimi + build kapisi.
# Kullanim: scripts/verify.sh [--types|--no-build]
#   --types     yalniz secili birlesimin (MINEPAINT_BACKEND, MINEPAINT_WINDOW) tip denetimi; compile.sh bunu kosar
#   --no-build  butun birlesimlerin tip denetimi + kapilar + ikili istemeyen testler

set -u

case "${1:-}" in
  ""|--types|--no-build) ;;
  *) echo "HATA: bilinmeyen secenek: $1 (--types ya da --no-build)" >&2; exit 1 ;;
esac

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=scripts/cflags.sh
. "$ROOT/scripts/cflags.sh"   # MP_SYSFLAGS: cmake/c_sysflags.txt (tek liste)

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

INCLUDES=("${MP_IATS[@]}")   # scripts/cflags.sh (asagida arka uc basina yeniden okunur)
TC_DIR="$(mktemp -d)"
trap 'rm -rf "${TC_DIR:?}"' EXIT

# Arac surumleri (Faz 12.1): gunlugun basinda; nixpkgs pinlenmez (kullanici karari), surumler kayitta kalir.
echo "araclar: $(patsopt --version 2>&1 | head -n 1)"
echo "araclar: $(clang --version | head -n 1); $(gcc --version | head -n 1); $(python3 --version 2>&1)"
echo "araclar: $(cmake --version | head -n 1); cbmc $(cbmc --version 2>/dev/null || echo yok)"

fail=0
total=0

# Tip denetimleri paralel kosar (en cok MP_BUILD_JOBS, varsayilan 8). Her is kendi numarasiyla yazar: gecen `.ok`, kalan ya da
# yarida olen is `.ok` BIRAKMAZ ve hata sayilir. tc_collect hepsini bekler, hatalari baslatma sirasiyla yazar.
TC_JOBS="${MP_BUILD_JOBS:-8}"
tc_first=1
tc_start() {   # <gorunen ad> <kip> <dosya>
  while [ "$(jobs -rp | wc -l)" -ge "$TC_JOBS" ]; do wait -n; done
  total=$((total + 1))
  local n="$TC_DIR/$total"
  echo "$1" > "$n.name"
  { patsopt -tc "${INCLUDES[@]}" "$2" "$3" > "$n.log" 2>&1 && : > "$n.ok"; } &
}
tc_collect() {
  local i
  wait
  for ((i = tc_first; i <= total; i++)); do
    [ ! -e "$TC_DIR/$i.ok" ] || continue
    fail=$((fail + 1))
    echo "FAIL $(cat "$TC_DIR/$i.name")"
    head -n 20 "$TC_DIR/$i.log"
  done
  tc_first=$((total + 1))
}
check_file() { tc_start "$2" "$1" "$2"; }

# Her birlesim ("cizim:pencere"; src/surf_* dizinleri) kendi yollariyla: ortak birimler her birinin durum tipine karsi
# ayrica denetlenir.
use_combo() { MINEPAINT_BACKEND="${1%:*}"; MINEPAINT_WINDOW="${1#*:}"; . "$ROOT/scripts/cflags.sh"; INCLUDES=("${MP_IATS[@]}"); }
DEFAULT_COMBO="$MP_BACKEND:$MP_WINDOW"


# .hats dosyalari tek basina da tip denetiminden gecmeli (include edenlerin ortak on ekiyle).
check_hats() {
  local h="$1" wrapper
  if head -n 5 "$h" | grep -q '^// fragment:'; then return 0; fi
  wrapper="$(mktemp -p "$TC_DIR" --suffix=.dats)"
  {
    echo '#include "share/atspre_define.hats"'
    echo '#include "share/atspre_staload.hats"'
    echo '#include "draw_engine/minepaint_types.hats"'
    echo '#include "sys/airlock.hats"'
    echo "#include \"$ROOT/$h\""
  } > "$wrapper"
  tc_start "$h (tek basina)" -d "$wrapper"
}
TC_COMBOS=("${MP_COMBOS[@]}")
[ "${1:-}" != "--types" ] || TC_COMBOS=("$DEFAULT_COMBO")
for combo in "${TC_COMBOS[@]}"; do
  use_combo "$combo"
  while IFS= read -r f; do check_file -s "$f"; done < <(mp_src_files '*.sats')
  while IFS= read -r f; do check_file -d "$f"; done < <(mp_src_files '*.dats')
  while IFS= read -r f; do check_hats "$f"; done < <(mp_src_files '*.hats')
done
tc_collect
use_combo "$DEFAULT_COMBO"

if [ "${1:-}" = "--types" ]; then
  echo "patsopt -tc ($DEFAULT_COMBO): total=$total fail=$fail"
  [ "$fail" -eq 0 ]; exit
fi

# Kural kapisi (.agents/skills/ats2-safety-guarantees/SKILL.md G01..G30 + eski R1..R19): yasakli simgeler,
# assume sahipleri, praxi yeri, metriksiz ozyineleme, kacis yapilari, sinir listeleri. Rapor kipindeki kurallar
# `[rapor]` ile yazilir. G28 strict varsayilan: her kapi --strict ile kosar (tablo/ratchet HEAD'e gore buyumesi commit'ten
# once engeller). Mesru buyume icin VERIFY_ALLOW_GROWTH=1 eski rapor kipine doner (gorunur satir; gerekce commit mesajinda).
STRICT_FLAG=(--strict)
if [ "${VERIFY_ALLOW_GROWTH:-0}" = "1" ]; then
  STRICT_FLAG=(); echo "UYARI VERIFY_ALLOW_GROWTH=1: kapilar --strict olmadan (G28 buyume yalniz [rapor])"
fi
run_gate() {
  local name="$1"; shift
  total=$((total + 1))
  if ! "$@"; then
    fail=$((fail + 1)); echo "FAIL $name"
  fi
}
run_gate "kural kapisi (scripts/check_rules.py)" python3 scripts/check_rules.py "${STRICT_FLAG[@]}"
# Yalniz POSIX.1-2008 / C99 (glibc/GNU uzantisi yok): baglama tablosu ve ozellik makrosu; ikili denetimi asagida.
run_gate "POSIX kapisi (scripts/check_posix.py)" python3 scripts/check_posix.py
run_gate "POSIX kapisi oz-sinamasi" python3 scripts/check_posix.py --selftest
# Windows arka uclari: yalniz tablodaki Win32 islevleri ve COM yontemleri.
run_gate "Windows kapisi (scripts/check_win32.py)" python3 scripts/check_win32.py
run_gate "Windows kapisi oz-sinamasi" python3 scripts/check_win32.py --selftest
# Wayland protokolu: win_wl'deki her istek/olay numarasi, arguman yeri ve surum resmi XML'e karsi.
run_gate "Wayland protokol kapisi (scripts/check_wayland.py)" python3 scripts/check_wayland.py
run_gate "Wayland protokol kapisi oz-sinamasi" python3 scripts/check_wayland.py --selftest
# G24 modul sinirlari (M001..M004) + G21 ham dis dunya yuzleri (M005, yalniz kuculen ice alici tablosu),
# etki koku / tek acilis (M006), saf cekirdek (M007: draw_engine/brushes/effect kabuk/etki yuzu ve *_IO kaniti yok) ve
# kabuk modulu icinde saf/kabuk ayrimi (M008: canvas *_pure ve ui; GL kabugunda aritmetik yok).
run_gate "modul kapisi (scripts/check_modules.py)" python3 scripts/check_modules.py "${STRICT_FLAG[@]}"
# G19 AST ikinci gorusu: patsopt --jsonize-2 ile regex kapisinin kacirdigini (gate=MISSED) yakalar.
run_gate "AST kapisi (scripts/check_ast.py)" python3 scripts/check_ast.py "${STRICT_FLAG[@]}"
# G18 C baglama imzalari (clang JSON AST).
if command -v clang > /dev/null 2>&1; then
  run_gate "C baglama kapisi (scripts/check_c_bindings.py)" python3 scripts/check_c_bindings.py "${STRICT_FLAG[@]}"
  # Windows baglamalari MinGW basliklarina karsi: nix-shell windows.nix.
  if [ -n "${MINEPAINT_WINCC:-}" ]; then
    run_gate "C baglama kapisi (Windows, cpu)" env MINEPAINT_BACKEND=cpu MINEPAINT_WINDOW=win32 python3 scripts/check_c_bindings.py "${STRICT_FLAG[@]}"
    run_gate "C baglama kapisi (Windows, dx)" env MINEPAINT_BACKEND=dx MINEPAINT_WINDOW=win32 python3 scripts/check_c_bindings.py "${STRICT_FLAG[@]}"
  else
    echo "ATLANDI C baglama kapisi (Windows): nix-shell windows.nix degil"
  fi
fi
# G12 (C tarafi): uretilen C'nin cagri grafiginde cevrim kalmamali (patsopt kuyruk cagrilarini goto'ya cevirmeli).
if command -v clang > /dev/null 2>&1; then
  for combo in "${MP_COMBOS[@]}"; do   # cagri cizgesi tum programindir: birlesim basina bir kosu
    if [ "${combo#*:}" = win32 ] && [ -z "${MINEPAINT_WINCC:-}" ]; then
      echo "ATLANDI kuyruk-cagri kapisi ($combo): nix-shell windows.nix degil"; continue
    fi
    run_gate "kuyruk-cagri kapisi (scripts/check_tailcall.py, $combo)" env MINEPAINT_BACKEND="${combo%:*}" MINEPAINT_WINDOW="${combo#*:}" python3 scripts/check_tailcall.py
  done
fi

# G27 negatif tip testleri + G13/G20 calisma zamani durma testleri.
run_gate "log satiri envanteri (scripts/check_log_inventory.py)" python3 scripts/check_log_inventory.py
run_gate "ispat kapsami (scripts/check_proof_coverage.py)" python3 scripts/check_proof_coverage.py
# Ayar/girdi destek tablosu (T8): katalogun kurdugu her ayar motorca okunur ya da gerekceli kabul edilmis eksiktir,
# kaydiricilarin ayari okunur (PİGMENT bekleyen karar), girdi cercevesi input_id.sats ile ayni sirada.
run_gate "ayar destek kapisi (scripts/check_settings.py)" python3 scripts/check_settings.py
run_gate "ayar destek kapisi oz-sinamasi" python3 scripts/check_settings.py --selftest
run_gate "ispat kapsami oz-sinamasi" python3 scripts/check_proof_coverage.py --selftest
run_gate "sayac tablosu (scripts/check_counters.py; sayac yalniz iner)" python3 scripts/check_counters.py "${STRICT_FLAG[@]}"
run_gate "negatif testler (scripts/negative_tests.sh)" bash scripts/negative_tests.sh
# Bellek testleri: uygulama ile ayni bayraklar (ATS libc ayiricisi) + ASan/LeakSanitizer: dengeli program temiz, sizinti
# raporlanir, cift/gecersiz serbest birakma ASan'da, tasan calloc arac zincirinin libc ayiricisinda durur.
run_gate "bellek testleri (tests/alloc/run.sh)" bash tests/alloc/run.sh
# Firca motoru altin testi: saf motor + katalog + sys, GL/X11 kutuphanesiz kaydedici surucu; dab izi altin SHA-256
# ile bayt bayt ayni; ASan + LeakSanitizer ile derlenir ve sizinti bulunursa basarisiz olur.
run_gate "motor altin testi (tests/engine/run.sh)" bash tests/engine/run.sh
run_gate "libmypaint 1.6.1 referans fark testi (tests/refdiff/run.sh)" bash tests/refdiff/run.sh
# Canvas GL iz testi: gercek canvas (saf dosyalar + GL kabugu) + motor, kaydedici GL (libGL yok); GL izi altin SHA-256
# ile bayt bayt ayni, LeakSanitizer temiz; hareket basina dab tavani (MAX_DABS_PER_MOTION) kesme spesifikasyonu.
run_gate "canvas GL iz testi (tests/canvas/run.sh)" bash tests/canvas/run.sh
# ui testleri: kenar cubugu GL izi (tum ui birimleri + ortak kaydedici GL, libGL/canvas yok; refactor oncesi agacin
# iziyle bayt bayt ayni altin SHA-256, LeakSanitizer temiz) ve GL'siz yerlesim testi (yorumlayici baglanmaz; isabet <-> cizim).
run_gate "ui testleri (tests/ui/run.sh)" bash tests/ui/run.sh
# Olay dongusunun saf adimi: basliksiz altin test (X/GL/canvas/yorumlayici baglanmaz; cozulmus olay ve yanit dizisi
# -> plan izi tests/app/golden.txt ile bayt bayt ayni, LeakSanitizer temiz).
run_gate "uygulama adimi testi (tests/app/run.sh)" bash tests/app/run.sh
# Geri al / yinele defteri (canvas/history_pure): bagimsiz C referans modeline karsi 200 bin islemlik deterministik
# dizi + halka sarma, yineleme kesme, havuz tahliyesi, tasma, seri tasmasi ve dab blok araligi; ASan + UBSan + LSan.
run_gate "gecmis defteri testi (tests/history/run.sh)" bash tests/history/run.sh
# CPU arka ucunun saf cekirdekleri (src/gfx_cpu/*_pure): bagimsiz cift duyarlikli referans, artimli kare = tam kare, tarayici
# (ASan + UBSan + LSan) ve deg_cos_sin tam sayimi.
run_gate "CPU cizim cekirdekleri testi (tests/gfx_cpu/run.sh)" bash tests/gfx_cpu/run.sh
# Kosarken istenen bellek: halka sayimi (tam sayim), kameranin bellek yetmezliginde durmasi, calloc hata enjeksiyonu.
run_gate "Bellek yetmezligi testi (tests/gfx_cpu/memory_run.sh)" bash tests/gfx_cpu/memory_run.sh
# sys/fmath matematiksel dogruluk (MPFR referansi; ayrinti tests/fmath/fmath_main.c): varsayilan HIZLI kip (ornek alt
# kumeler). TAM kip (--full: tek degiskenliler tum 2^32, 10^9 rastgele ciftler) yalniz sys/fmath.{dats,sats} ya da
# tests/fmath (ya da tam sayim kaydinin dayandigi sys/nzfloat) HEAD'e gore degistiyse ya da tests/fmath izlenmeyen dosya
# iceriyorsa calisir; yesil tam kosu tests/fmath/exhaustive.txt kaydini yeniler (hizli kip bayat kaydi reddeder).
fmath_mode=()
if ! git diff --quiet HEAD -- src/sys/fmath.dats src/sys/fmath.sats src/sys/nzfloat.dats src/sys/nzfloat.sats tests/fmath \
       2> /dev/null \
   || [ -n "$(git ls-files --others --exclude-standard -- tests/fmath 2> /dev/null)" ]; then
  fmath_mode=(--full)
fi
echo "fmath kipi: ${fmath_mode[0]:-hizli}"
run_gate "sys/fmath MPFR dogruluk testi (tests/fmath/run.sh ${fmath_mode[*]})" bash tests/fmath/run.sh "${fmath_mode[@]}"
# glRotatef acisi (canvas/dab_pure.dats dab_angle_deg) tam sayim: tum 2^32 float girdide uretilen islev isaretli
# fmodf(|a|, 360) ile bit bit ayni, NaN / +-inf -> +0, |sonuc| < 360 (16 is parcacigi, birkac saniye; her kosuda).
run_gate "dab acisi tam sayim testi (tests/dab_angle/run.sh)" bash tests/dab_angle/run.sh
# XI2 kalem yolu: gercek xi2/xi2_axis/input + sahte libX11/libXi (X sunucusu gerekmez).
run_gate "XI2 kosum takimi (scripts/xi2_tests.sh)" bash scripts/xi2_tests.sh
# Wayland saf cekirdegi: tus haritasi butun duzenlerde libxkbcommon ile ayni; basinc tam sayimi.
# Isletim sistemi katmani: yuzlerin sozlesmesi gercek ve sahte arka ucta, oturum kaydi butun hata ikilileriyle.
run_gate "isletim sistemi katmani testleri (tests/os/run.sh)" bash tests/os/run.sh
run_gate "Wayland saf cekirdek testleri (tests/wayland/run.sh)" bash tests/wayland/run.sh
# Windows arka uclarinin Linux'ta (ASan + UBSan) kosan yarisi; gerisi verify_windows'ta, wine ile.
run_gate "Win32 penceresi, sahte Win32 ile (tests/windows/run.sh)" bash tests/windows/run.sh
run_gate "Direct3D saf cekirdekleri (tests/windows/gfx_run.sh pure)" bash tests/windows/gfx_run.sh pure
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
run_gate "sayac tablosu oz-sinamasi" python3 scripts/check_counters.py --selftest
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

# Her arka uc (gl, cpu) icin: Debug ikili, POSIX sembol denetimi, ASan ikilisi, duman ve hata enjeksiyonu testleri. Dizinler:
# BUILD_DIR / ASAN_BUILD_DIR (GL) ve bunlarin -cpu ekli esleri. CPU ikilisi ayrica libGL baglamaz.
BUILD_DIR="${BUILD_DIR:-build-verify}"
ASAN_DIR="${ASAN_BUILD_DIR:-build-verify-asan}"
verify_backend() {
  local be="$1" bin="$2" asan="$3"
  cmake -S . -B "$bin" -DCMAKE_BUILD_TYPE=Debug -DMINEPAINT_BACKEND="$be" > /dev/null || return 1
  # Bellek: paralel derleme tavani (MP_BUILD_JOBS, varsayilan 8).
  cmake --build "$bin" -j"${MP_BUILD_JOBS:-8}" || return 1
  python3 scripts/check_posix.py --binary "$bin/minepaint" || return 1
  if [ "$be" = cpu ] && readelf -d "$bin/minepaint" | grep -Eq 'NEEDED.*lib(GL|OpenGL|GLX|EGL)'; then
    echo "HATA: CPU ikilisi GL kutuphanesi bagliyor"; return 1
  fi
  # Ikinci ikili: ASan + LeakSanitizer (+ UBSan) derlemesi, AYRI dizinde ve birincinin derlemesi BITTIKTEN SONRA (ardisik;
  # ayni anda iki derleme bellegi ikiye katlar). src/ altinda elle yazilmis ayirici yoktur: sizinti denetimi bu ikilinin
  # LeakSanitizer cikis taramasidir (app_smoke.sh (e), (f2), (g)); "kare dongusunde tahsis yok" ise statik kanittir
  # (scripts/check_tailcall.py T006).
  cmake -S . -B "$asan" -DCMAKE_BUILD_TYPE=Debug -DMINEPAINT_SANITIZERS=ON -DMINEPAINT_BACKEND="$be" > /dev/null || return 1
  cmake --build "$asan" -j"${MP_BUILD_JOBS:-8}" || return 1
  # Uctan uca duman testi (bassiz X): Xvfb ve xdotool PATH'te ise kosar, yoksa betik kendisi atlar; (h) geri al piksel
  # denetimi icin xwd de gerekir (nix-shell -p xdotool xorg.xwd), yoksa yalniz (h) atlanir.
  bash scripts/app_smoke.sh "$bin/minepaint" "$asan/minepaint" || return 1
  # Oturum G/C hata enjeksiyonu (LD_PRELOAD shim, gercek ikili; Xvfb/xdotool yoksa atlar). Normal (ASan'siz) ikili: shim
  # libc islevlerini araya girer.
  bash scripts/fault_tests.sh "$bin/minepaint" || return 1
  # Boyut degisirken dock kopyasi: surucunun tamponu ilk sunmaya dek eski boyda kalir (Xvfb/xdotool yoksa atlar).
  if [ "$be" = gl ]; then python3 tests/x11/gl_resize.py "$bin/minepaint" || return 1; fi
}
verify_backend gl "$BUILD_DIR" "$ASAN_DIR" || exit 1
verify_backend cpu "$BUILD_DIR-cpu" "$ASAN_DIR-cpu" || exit 1
# Wayland (CPU): ikili, sembol denetimi, ASan ikilisi, sahte bilesimciyle uctan uca, X11 ikilisiyle piksel karsilastirmasi ve weston.
verify_wayland() {
  local bin="$1" asan="$2" x11="$3"
  cmake -S . -B "$bin" -DCMAKE_BUILD_TYPE=Debug -DMINEPAINT_BACKEND=cpu -DMINEPAINT_WINDOW=wayland > /dev/null || return 1
  cmake --build "$bin" -j"${MP_BUILD_JOBS:-8}" || return 1
  python3 scripts/check_posix.py --binary "$bin/minepaint" || return 1
  if readelf -d "$bin/minepaint" | grep -Eq 'NEEDED.*lib(X|GL|OpenGL|EGL|wayland)'; then
    echo "HATA: Wayland CPU ikilisi X, GL ya da libwayland bagliyor"; return 1
  fi
  cmake -S . -B "$asan" -DCMAKE_BUILD_TYPE=Debug -DMINEPAINT_SANITIZERS=ON -DMINEPAINT_BACKEND=cpu -DMINEPAINT_WINDOW=wayland > /dev/null || return 1
  cmake --build "$asan" -j"${MP_BUILD_JOBS:-8}" || return 1
  python3 tests/wayland/e2e.py "$bin/minepaint" "$asan/minepaint" || return 1
  python3 tests/wayland/compare_x11.py "$x11/minepaint" "$bin/minepaint" || return 1
  bash scripts/weston_smoke.sh "$bin/minepaint" "$asan/minepaint" || return 1
}
verify_wayland "$BUILD_DIR-cpu-wl" "$ASAN_DIR-cpu-wl" "$BUILD_DIR-cpu" || exit 1
# Wayland (GL): ikili X'siz (libOpenGL, libEGL, libgbm); acilabilen her ekran karti dugumunde sahte bilesimci ve ekransiz weston.
verify_wayland_gl() {
  local bin="$1" asan="$2" node seen=0
  cmake -S . -B "$bin" -DCMAKE_BUILD_TYPE=Debug -DMINEPAINT_BACKEND=gl -DMINEPAINT_WINDOW=wayland > /dev/null || return 1
  cmake --build "$bin" -j"${MP_BUILD_JOBS:-8}" || return 1
  python3 scripts/check_posix.py --binary "$bin/minepaint" || return 1
  if readelf -d "$bin/minepaint" | grep -Eq 'NEEDED.*lib(X|GL\.|GLX|wayland)'; then
    echo "HATA: Wayland GL ikilisi X, GLX ya da libwayland bagliyor"; return 1
  fi
  cmake -S . -B "$asan" -DCMAKE_BUILD_TYPE=Debug -DMINEPAINT_SANITIZERS=ON -DMINEPAINT_BACKEND=gl -DMINEPAINT_WINDOW=wayland > /dev/null || return 1
  cmake --build "$asan" -j"${MP_BUILD_JOBS:-8}" || return 1
  for node in /dev/dri/renderD*; do
    [ -r "$node" ] && [ -w "$node" ] || continue
    seen=1
    echo "wayland gl: $node"
    python3 tests/wayland/e2e.py "$bin/minepaint" "$asan/minepaint" --gpu "$node" || return 1
  done
  [ "$seen" = 1 ] || { echo "ATLANDI Wayland GL kosulari: acilabilen /dev/dri/renderD* yok"; return 0; }
  python3 tests/wayland/weston_gpu.py "$bin/minepaint" || return 1
}
verify_wayland_gl "$BUILD_DIR-gl-wl" "$ASAN_DIR-gl-wl" || exit 1
# Windows: iki .exe, ice aktarma denetimi ve wine'da sinamalar (isletim sistemi, pencere, CPU yuzeyi, Direct3D sahneleri ve hata
# enjeksiyonu, butun program). nix-shell windows.nix gerekir. Ekran karti gerekmez: Direct3D wine'in kendi surucusuyle ve dxvk +
# lavapipe ile kosar. VERIFY_WIN_ICD="nvidia radeon": butun program o kartlarda da kosar.
verify_windows() {
  local dir="$1" x11="$2" gl="$3" be icd args=(--dxvk lvp)
  if [ -z "${MINEPAINT_WINCC:-}" ] || [ -z "${MINEPAINT_WINE:-}" ]; then
    echo "ATLANDI Windows ikilileri ve wine sinamalari: nix-shell windows.nix degil"; return 0
  fi
  for be in cpu dx; do
    cmake -S . -B "$dir-$be" -DCMAKE_BUILD_TYPE=Release -DMINEPAINT_BACKEND="$be" -DMINEPAINT_WINDOW=win32 -DMINEPAINT_MARCH=x86-64-v3 > /dev/null || return 1
    cmake --build "$dir-$be" -j"${MP_BUILD_JOBS:-8}" || return 1
    python3 scripts/check_win32.py --binary "$dir-$be/minepaint.exe" || return 1
  done
  bash tests/os/run_win.sh || return 1
  bash tests/windows/run_window.sh || return 1
  python3 tests/surf_cpu_win32/surf_test.py || return 1
  bash tests/windows/gfx_run.sh scene || return 1
  bash tests/windows/gfx_run.sh faults || return 1
  for icd in ${VERIFY_WIN_ICD:-}; do args+=(--dxvk "$icd"); done
  python3 tests/windows/e2e.py "$dir-cpu/minepaint.exe" "$dir-dx/minepaint.exe" --linux "$x11/minepaint" --linux-gl "$gl/minepaint" "${args[@]}" || return 1
}
verify_windows "$BUILD_DIR-win" "$BUILD_DIR-cpu" "$BUILD_DIR" || exit 1
# Yeniden uretilebilir derleme (iki temiz Release dizini, strip edilmis ikililer ayni; ardisik derleme).
bash scripts/repro_check.sh || exit 1
# musl'e statik tek ikili (CPU arka ucu). Statik X kutuphaneleri ilk seferde kaynaktan derlendigi icin istege bagli.
if [ "${VERIFY_MUSL:-0}" = "1" ]; then
  bash scripts/musl_check.sh build-verify-musl x11 || exit 1
  bash scripts/musl_check.sh build-verify-musl-wl wayland || exit 1
else
  echo "ATLANDI musl statik ikili (scripts/musl_check.sh): VERIFY_MUSL=1 degil"
fi
echo "verify: OK"
