// Dosya eslemesi olculen boyu ister: bildirilen boya guvenip olcmeden eslemek derlenmez.
// modul: win_wl
// beklenen: proof arity mismatch
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "win_wl/posix.sats"

fn bad{i:nat}{n:pos}(cio: !WIN_IO(0) | f: !FdAt(i), n: size_t(n)):<!exn,!ref,!wrt> void = let
    val (pf | p) = c_mmap(cio | the_null_ptr, n, MAP_READ, MAP_COPY, f, 0L)
in
    if eq_ptr1_ptr1(p, MAP_FAILED) then let
        prval None_v() = pf
    in
    end else let
        prval Some_v(m) = pf
        val _ = c_munmap(cio, m | p, n)
    in
    end
end
