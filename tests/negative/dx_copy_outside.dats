// Kopya bolgesi hedef dokunun disina tasamaz (64 piksellik karalamaya 100'den baslayan blok).
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), dst: !Com(d, DkTex(64, 64), 1), src: !Com(d, DkTex(1024, 1024), 1), b: &Box(0, 0, 64, 64)
):<!exn,!ref,!wrt> void = ctx_copy(gio, pc | c, dst, 0u, 100u, 0u, 0u, src, 0u, b)
