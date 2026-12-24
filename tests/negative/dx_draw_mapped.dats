// Halka eslenmisken (Unmap yapilmadan) cizilemez.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c:agz}{v,n:nat}(
    gio: !DX_IO, pc: !ctx_v(c, d, 1, 1), pi: inked_v(d, v, n) | c: ptr(c), v: uint(v), n: uint(n)
):<!exn,!ref,!wrt> void = ctx_draw(gio, pc, pi | c, n, v)
