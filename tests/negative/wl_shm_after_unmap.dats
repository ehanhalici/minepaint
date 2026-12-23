// Eslemesi kaldirilmis ekran tamponuna yazilamaz.
// modul: win_wl
// beklenen: the linear dynamic variable \[pf\$[0-9]+\([0-9-]+\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"
staload "win_wl/shm.sats"

fn bad{l:addr}{n:pos}(cio: !WIN_IO(0), pf: px_map_v(l, n) | p: ptr(l), z: size_t(4 * n)):<!exn,!ref,!wrt> void = let
    val () = shm_unmap(cio, pf | p, z)
in
    shm_unmap(cio, pf | p, z)
end
