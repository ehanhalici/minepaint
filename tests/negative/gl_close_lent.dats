// Aygit yasarken tanitici kapatilamaz.
// modul: surf_gl_wl
// beklenen: error\(3\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_wl/posix.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"

fn bad{l:agz}{i:nat}(cio: !WIN_IO(0), pd: !dev_v(l, i, 0) | f: FdLent(i)):<!exn,!ref,!wrt> int = c_close(f)
