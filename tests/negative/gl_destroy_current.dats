// Yururlukteki EGL yuzeyi yikilamaz: EGL yikimi erteler, altindaki GBM yuzeyi birakilinca surucu olu bellege yazar.
// modul: surf_gl_wl
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_wl/posix.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"

fn bad{p,s,e,l:agz}{n,k:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, e) >> dpy_v(p, l, n - 1, e), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, k, 0), pe: esurf_v(e, s, p) | p: ptr(p), e: ptr(e)
):<!exn,!ref,!wrt> EglBool = eglDestroySurface(cio, pp, ps, pe | p, e)
