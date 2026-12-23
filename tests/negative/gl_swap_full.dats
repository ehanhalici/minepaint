// Bos tampon sinanmadan takas izni alinamaz.
// modul: surf_gl_wl
// beklenen: error\(3\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_wl/posix.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"

fn bad{s,l:agz}{k:int}(cio: !WIN_IO(0), ps: !gsurf_v(s, l, k, 1) | s: ptr(s)):<!exn,!ref,!wrt> (swap_v(s) | int) = let
    val (pf | r) = gbm_surface_has_free_buffers(cio, ps | s)
    prval Some_v(pw) = pf
in
    (pw | r)
end
