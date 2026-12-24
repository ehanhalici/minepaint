// Arka tamponu disarida tutulan takas zinciri boyutlandirilamaz.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{c,d:addr}{s:agz}{w,h:int}(
    gio: !DX_IO, ps: !chain_v(s, d, 1, w, h) >> chain_v(s, d, 1, 640, 480), pc: !ctx_v(c, d, 0, 0) | s: ptr(s)
):<!exn,!ref,!wrt> int = chain_resize(gio, ps, pc | s, 0u, 640u, 480u, FMT_RGBA8, 0u)
