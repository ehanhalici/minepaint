// Baglami ya da yuzeyi duran EGL ekrani kapatilamaz.
// modul: surf_gl_wl
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_wl/posix.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"

fn bad{p,l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, n - 1), pp: dpy_v(p, l, 1, null) | p: ptr(p)
):<!exn,!ref,!wrt> EglBool = eglTerminate(cio, pd, pp | p)
