// Kilitli karesi olan GBM yuzeyi birakilamaz.
// modul: surf_gl_wl
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_wl/posix.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"

fn bad{s,l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, n - 1), ps: gsurf_v(s, l, 1, 0) | s: ptr(s)
):<!exn,!ref,!wrt> void = gbm_surface_destroy(cio, pd, ps | s)
