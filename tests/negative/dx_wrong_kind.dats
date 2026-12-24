// Dokunun kendisi okuma gorunumu yerine baglanamaz.
// modul: gfx
// beklenen: mismatch of static terms|unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c,p:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t), pf: !Com(d, DkTex(64, 64), 1) @ p | c: ptr(c), p: ptr(p)
):<!exn,!ref,!wrt> void = ctx_srv(gio, pc, pf | c, 0u, 1u, p)
