// Cizim bitmeden (glFinish) takas yapilamaz: NVIDIA son komutlari kareye yazmaz.
// modul: surf_gl_wl
// beklenen: error\(3\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_wl/posix.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"

fn bad{p,s,e,l:agz}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, e), pe: !esurf_v(e, s, p), pw: swap_v(s) | p: ptr(p), e: ptr(e)
):<!exn,!ref,!wrt> [r:nat] (option_v(front_v(s), r > 0) | uint(r)) = eglSwapBuffers(cio, pp, pe, pw | p, e)
