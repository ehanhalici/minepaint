#!/usr/bin/env bash
# scripts/cflags.sh: `source scripts/cflags.sh` doldurur
#   MP_BACKEND    cizim arka ucu: MINEPAINT_BACKEND ortam degiskeni (gl | cpu; varsayilan gl, CMake ile ayni ad)
#   MP_BACKENDS   agacta bulunan arka uclar (src/gfx_<ad> dizini olanlar; hicbiri yoksa gl)
#   MP_SYSFLAGS   cmake/c_sysflags.txt + cmake/c_sysflags_<arka uc>.txt (-D... ve `-include X` ciftleri; TEK liste)
#   MP_IATS       patsopt ice alma yollari (TEK liste): src, src/draw_engine, src/gfx_<arka uc>, PATSHOME
#   mp_src_files  `mp_src_files '*.dats'`: src/ altinda bu arka uca ait dosyalar (oteki arka ucun dizini haric), sirali
# Bu dosya yalniz okur; bayraklar cmake/ altindadir (CMakeLists.txt ve scripts/cflags.py de onlari okur).
_mp_cf_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MP_BACKEND="${MINEPAINT_BACKEND:-gl}"
case "$MP_BACKEND" in gl|cpu) ;; *) echo "HATA: MINEPAINT_BACKEND=$MP_BACKEND (gl ya da cpu olmali)" >&2; exit 1 ;; esac
MP_BACKENDS=()
for _mp_b in gl cpu; do [ -d "$_mp_cf_root/src/gfx_$_mp_b" ] && MP_BACKENDS+=("$_mp_b"); done
[ "${#MP_BACKENDS[@]}" -gt 0 ] || MP_BACKENDS=(gl)
mapfile -t MP_SYSFLAGS < <(grep -h -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$_mp_cf_root/cmake/c_sysflags.txt" \
                                "$_mp_cf_root/cmake/c_sysflags_$MP_BACKEND.txt")
MP_IATS=(-IATS src -IATS src/draw_engine -IATS "src/gfx_$MP_BACKEND" -IATS "${PATSHOME:-}" -IATS "${PATSHOME:-}/share")
mp_src_files() {
  local other=cpu; [ "$MP_BACKEND" = cpu ] && other=gl
  find src -path "src/gfx_$other" -prune -o -name "$1" -print | sort
}
unset _mp_cf_root _mp_b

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
