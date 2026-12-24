// Halkaya yazilmamis koseler cizilemez: ayni n icin kanit yalniz ring_unmap'ten gelir.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c:agz}{v:nat}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, 1), pi: inked_v(d, v, 6) | c: ptr(c), v: uint(v)
):<!exn,!ref,!wrt> void = ctx_draw(gio, pc, pi | c, 12u, v)
