#!/usr/bin/env bash
# scripts/cflags.sh: `source scripts/cflags.sh` doldurur
#   MP_BACKEND    cizim arka ucu: MINEPAINT_BACKEND ortam degiskeni (gl | cpu; varsayilan gl, CMake ile ayni ad)
#   MP_WINDOW     pencere arka ucu: MINEPAINT_WINDOW (x11 | wayland; varsayilan x11); degeri dizin adidir: x11 | wl
#   MP_OS         isletim sistemi arka ucu: MINEPAINT_OS (posix; varsayilan ve bugun tek deger); src/os_<ad>
#   MP_COMBOS     agacta bulunan birlesimler, "cizim:pencere" (src/surf_<cizim>_<pencere> dizini olanlar)
#   MP_SYSFLAGS   cmake/c_sysflags.txt + _<os>.txt + _<cizim>.txt + _<pencere>.txt + _<cizim>_<pencere>.txt (-D... ve `-include X`; TEK liste)
#   MP_IATS       patsopt ice alma yollari (TEK liste): src, src/draw_engine, secili gfx_/win_/surf_ dizinleri, PATSHOME
#   MP_SYS_UNITS  her testin bagladigi src/sys birimleri + secili isletim sistemi arka ucunun birimleri (TEK liste)
#   mp_src_files  `mp_src_files '*.dats'`: src/ altinda bu birlesime ait dosyalar (oteki arka uclarin dizinleri haric), sirali
# Bu dosya yalniz okur; bayraklar cmake/ altindadir (CMakeLists.txt ve scripts/cflags.py de onlari okur).
_mp_cf_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MP_BACKEND="${MINEPAINT_BACKEND:-gl}"
case "$MP_BACKEND" in gl|cpu) ;; *) echo "HATA: MINEPAINT_BACKEND=$MP_BACKEND (gl ya da cpu olmali)" >&2; exit 1 ;; esac
case "${MINEPAINT_WINDOW:-x11}" in
  x11) MP_WINDOW=x11 ;;
  wayland|wl) MP_WINDOW=wl ;;
  *) echo "HATA: MINEPAINT_WINDOW=$MINEPAINT_WINDOW (x11 ya da wayland olmali)" >&2; exit 1 ;;
esac
MP_OS="${MINEPAINT_OS:-posix}"
case "$MP_OS" in posix) ;; *) echo "HATA: MINEPAINT_OS=$MP_OS (posix olmali)" >&2; exit 1 ;; esac
MP_COMBOS=()
for _mp_w in x11 wl; do for _mp_b in gl cpu; do
  [ -d "$_mp_cf_root/src/surf_${_mp_b}_$_mp_w" ] && MP_COMBOS+=("$_mp_b:$_mp_w")
done; done
mapfile -t MP_SYSFLAGS < <(grep -h -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$_mp_cf_root/cmake/c_sysflags.txt" "$_mp_cf_root/cmake/c_sysflags_$MP_OS.txt" \
                                "$_mp_cf_root/cmake/c_sysflags_$MP_BACKEND.txt" "$_mp_cf_root/cmake/c_sysflags_$MP_WINDOW.txt" \
                                "$_mp_cf_root/cmake/c_sysflags_${MP_BACKEND}_$MP_WINDOW.txt")
MP_IATS=(-IATS src -IATS src/draw_engine -IATS "src/gfx_$MP_BACKEND" -IATS "src/win_$MP_WINDOW"
         -IATS "src/surf_${MP_BACKEND}_$MP_WINDOW" -IATS "${PATSHOME:-}" -IATS "${PATSHOME:-}/share")
MP_SYS_UNITS=(src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats)
for _mp_u in "$_mp_cf_root/src/os_$MP_OS"/*.dats; do MP_SYS_UNITS+=("src/os_$MP_OS/${_mp_u##*/}"); done
mp_src_files() {
  find src \( \( -path 'src/gfx_*' ! -path "src/gfx_$MP_BACKEND" \) -o \( -path 'src/win_*' ! -path "src/win_$MP_WINDOW" \) \
    -o \( -path 'src/os_*' ! -path "src/os_$MP_OS" \) \
    -o \( -path 'src/surf_*' ! -path "src/surf_${MP_BACKEND}_$MP_WINDOW" \) \) -type d -prune -o -name "$1" -print | sort
}
unset _mp_cf_root _mp_b _mp_w _mp_u

# Sizinti/bellek denetimi (ASan + LeakSanitizer): src/ altinda elle yazilmis ayirici YOKTUR; ATS tahsisleri arac
# zincirinin libc ayiricisindan (cmake/c_sysflags.txt -DATS_MEMALLOC_LIBC) gecer ve sizinti denetimi LeakSanitizer'dir.
#   MP_ASAN_FLAGS   derleme VE baglama bayraklari (ASan, LSan'i icerir)
#   MP_ASAN_ENV     env(1) argumanlari: sizinti raporu = surecin sifirdan farkli cikisi (bastirma dosyasi YOK;
#                   kutuphanesiz test suruculeri icin)
#   MP_ASAN_ENV_APP ayni + tests/lsan.supp (yalniz ucuncu taraf kutuphane cerceveleri; X11/GL calistiran gercek ikili)
_mp_cf_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MP_ASAN_FLAGS=(-fsanitize=address -fno-omit-frame-pointer)
MP_ASAN_ENV=(ASAN_OPTIONS="detect_leaks=1:abort_on_error=0:halt_on_error=1" UBSAN_OPTIONS="print_stacktrace=1:halt_on_error=1")
MP_ASAN_ENV_APP=(ASAN_OPTIONS="detect_leaks=1:abort_on_error=0:halt_on_error=1"
                 LSAN_OPTIONS="suppressions=$_mp_cf_root/tests/lsan.supp:print_suppressions=0")
unset _mp_cf_root
