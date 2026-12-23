// mmap sonucu MAP_FAILED ile karsilastirilmadan kullanilamaz: bellek kaniti yalniz basarida cikar.
// modul: win_wl
// beklenen: pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"

fn bad{i:nat}{n:pos}{s:int | n <= s}(has: FILE_SIZE(i, 0, s), cio: !WIN_IO(0) | f: !FdAt(i), n: size_t(n)):<!exn,!ref,!wrt> int = let
    val (pf | p) = c_mmap(has, cio | the_null_ptr, n, MAP_READ, MAP_COPY, f, 0L)
    prval Some_v(@(pa, pu)) = pf
in
    c_munmap(cio, @(pa, pu) | p, n)
end
