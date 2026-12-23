#!/usr/bin/env bash
# scripts/cflags.sh: `source scripts/cflags.sh` doldurur
#   MP_BACKEND    cizim arka ucu: MINEPAINT_BACKEND ortam degiskeni (gl | cpu | dx; varsayilan gl, CMake ile ayni ad)
#   MP_WINDOW     pencere arka ucu: MINEPAINT_WINDOW (x11 | wayland | win32; varsayilan x11); degeri dizin adidir: x11 | wl | win32
#   MP_OS         isletim sistemi arka ucu: pencere arka ucu belirler: win32 -> win, otekiler posix (MINEPAINT_OS verilirse ayni olmalidir); src/os_<ad>
#   MP_COMBOS     agacta bulunan birlesimler, "cizim:pencere" (src/surf_<cizim>_<pencere> dizini olanlar)
#   MP_SYSFLAGS   cmake/c_sysflags.txt + _<os>.txt + _<cizim>.txt + _<pencere>.txt + _<cizim>_<pencere>.txt (-D... ve `-include X`; TEK liste)
#                 Windows'ta basa hedef secimi gelir (windows.nix; scripts/cflags.py target_flags ile ayni)
#   MP_CC         secili hedefin C derleyicisi (Windows: sarmalanmamis clang; windows.nix)
#   MP_IATS       patsopt ice alma yollari (TEK liste): src, src/draw_engine, secili gfx_/win_/surf_ dizinleri, PATSHOME
#   MP_SYS_UNITS  her testin bagladigi src/sys birimleri + secili isletim sistemi arka ucunun birimleri (TEK liste)
#   mp_src_files  `mp_src_files '*.dats'`: src/ altinda bu birlesime ait dosyalar (oteki arka uclarin dizinleri haric), sirali
# Bu dosya yalniz okur; bayraklar cmake/ altindadir (CMakeLists.txt ve scripts/cflags.py de onlari okur).
_mp_cf_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MP_BACKEND="${MINEPAINT_BACKEND:-gl}"
case "$MP_BACKEND" in gl|cpu|dx) ;; *) echo "HATA: MINEPAINT_BACKEND=$MP_BACKEND (gl, cpu ya da dx olmali)" >&2; exit 1 ;; esac
case "${MINEPAINT_WINDOW:-x11}" in
  x11) MP_WINDOW=x11 MP_OS=posix ;;
  wayland|wl) MP_WINDOW=wl MP_OS=posix ;;
  win32) MP_WINDOW=win32 MP_OS=win ;;
  *) echo "HATA: MINEPAINT_WINDOW=$MINEPAINT_WINDOW (x11, wayland ya da win32 olmali)" >&2; exit 1 ;;
esac
if [ "${MINEPAINT_OS:-$MP_OS}" != "$MP_OS" ]; then
  echo "HATA: MINEPAINT_OS=$MINEPAINT_OS (MINEPAINT_WINDOW=$MP_WINDOW icin $MP_OS olmali)" >&2; exit 1
fi
MP_COMBOS=()
for _mp_w in x11 wl win32; do for _mp_b in gl cpu dx; do
  [ -d "$_mp_cf_root/src/surf_${_mp_b}_$_mp_w" ] && MP_COMBOS+=("$_mp_b:$_mp_w")
done; done
mapfile -t MP_SYSFLAGS < <(grep -h -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$_mp_cf_root/cmake/c_sysflags.txt" "$_mp_cf_root/cmake/c_sysflags_$MP_OS.txt" \
                                "$_mp_cf_root/cmake/c_sysflags_$MP_BACKEND.txt" "$_mp_cf_root/cmake/c_sysflags_$MP_WINDOW.txt" \
                                "$_mp_cf_root/cmake/c_sysflags_${MP_BACKEND}_$MP_WINDOW.txt")
MP_CC=clang
if [ "$MP_OS" = win ]; then
  MP_CC="${MINEPAINT_WINCC:-MINEPAINT_WINCC-yok-nix-shell-windows.nix}"
  MP_SYSFLAGS=(--target=x86_64-w64-mingw32 -resource-dir "${MINEPAINT_WIN_RESOURCE_DIR:-}" -nostdlibinc -isystem "${MINEPAINT_MINGW_INCLUDE:-}"
               -I "${MINEPAINT_ATS_LLP64:-}" "${MP_SYSFLAGS[@]}")
fi
MP_IATS=(-IATS src -IATS src/draw_engine -IATS "src/gfx_$MP_BACKEND" -IATS "src/win_$MP_WINDOW"
         -IATS "src/surf_${MP_BACKEND}_$MP_WINDOW" -IATS "${PATSHOME:-}" -IATS "${PATSHOME:-}/share")
MP_SYS_UNITS=(src/sys/libc.dats src/sys/ret.dats src/sys/text_io.dats src/sys/nzfloat.dats src/sys/fmath.dats src/sys/stdio.dats)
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
