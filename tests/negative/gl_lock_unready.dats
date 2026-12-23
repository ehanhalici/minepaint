// Takas bitmeden (glFinish) kare kilitlenip bilesimciye verilemez.
// modul: surf_gl_wl
// beklenen: error\(3\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_wl/posix.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"

fn bad{s,l:agz}{k:int}(
    cio: !WIN_IO(0), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, m, 1), pf: front_v(s) | s: ptr(s)
):<!exn,!ref,!wrt> #[b:agez;m:int | born(b, k, m)] (option_v(bo_v(b, s), b > null) | ptr(b)) =
    gbm_surface_lock_front_buffer(cio, ps, pf | s)
