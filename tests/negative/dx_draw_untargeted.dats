// Cizim hedefi baglanmadan cizilemez (sunma hedefi cozer).
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c:agz}{s:agz}{k,w,h:int}{v,n:nat}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, 1) >> ctx_v(c, d, 0, 0), ps: !chain_v(s, d, k, w, h), pi: inked_v(d, v, n) |
    c: ptr(c), s: ptr(s), v: uint(v), n: uint(n)
):<!exn,!ref,!wrt> int = let
    val r = chain_present(gio, ps, pc | s, 0u, 0u)
    val () = ctx_draw(gio, pc, pi | c, n, v)
in
    r
end
