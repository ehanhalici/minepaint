// Cizim cagrisi cizim kaniti (WIN_IO(1)) olmadan yapilamaz; acilis kaniti yerine gecmez.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c:agz}{i,t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkBlend(i), 1)
):<!exn,!ref,!wrt> void = ctx_blend(cio, pc | c, x, the_null_ptr, SAMPLES_ALL)
