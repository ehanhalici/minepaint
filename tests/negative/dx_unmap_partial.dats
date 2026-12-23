// Yazilmamis yer yazilmis sayilamaz: Unmap'e verilen gorunum Vert (dolu) olmalidir.
// modul: gfx
// beklenen: mismatch of static terms|unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c:agz}{l,q:addr}(
    gio: !DX_IO, pc: !ctx_v(c, d, 1, 1) >> ctx_v(c, d, 0, 1), pk: kept_v(l, 0, q), pw: array_v(Vert?, q, 6),
    pr: array_v(Vert?, q + 6 * sizeof(Vert), RING_N - 6) | c: ptr(c), x: !Com(d, DkRing(0), 1) >> Com(d, DkRing(6), 1)
):<!exn,!ref,!wrt> (inked_v(d, 0, 6) | void) = ring_unmap(gio, pc, pk, pw, pr | c, x, 0u)
