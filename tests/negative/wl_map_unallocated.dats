// Kendi paylasilan bellegimiz de yeri ayrilmadan (posix_fallocate) eslenemez: yazarken cokerdi.
// modul: win_wl
// beklenen: proof arity mismatch
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"

fn bad{i:nat}{n:pos}(cio: !WIN_IO(0) | f: !FdAt(i), b: size_t(4 * n)):<!exn,!ref,!wrt> void = let
    val (pf | p) = c_mmap_px(cio | the_null_ptr, b, MAP_RW, MAP_BOTH, f, 0L)
in
    if eq_ptr1_ptr1(p, MAP_FAILED) then let
        prval None_v() = pf
    in
    end else let
        prval Some_v(m) = pf
        val _ = c_munmap_px(cio, m | p, b)
    in
    end
end
