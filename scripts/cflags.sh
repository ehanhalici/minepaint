#!/usr/bin/env bash
# scripts/cflags.sh: `source scripts/cflags.sh` doldurur
#   MP_SYSFLAGS   cmake/c_sysflags.txt'nin parcalari (-D... ve `-include X` ciftleri; TEK liste)
# Bu dosya yalniz okur; liste cmake/c_sysflags.txt'tedir (CMakeLists.txt ve scripts/cflags.py de onu okur).
_mp_cf_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mapfile -t MP_SYSFLAGS < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$_mp_cf_root/cmake/c_sysflags.txt")
unset _mp_cf_root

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
