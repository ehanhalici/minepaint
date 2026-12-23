// Ekran kartinin okuyor olabilecegi koselere (v'den oncesi) yazma izni yoktur: suren halka v = u'dan baslar.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{c:agz}{u:pos | u <= RING_N}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, 1) >> ctx_v(c, d, b, 1) | c: ptr(c), x: !Com(d, DkRing(u), 1) >> Com(d, DkRing(z), 1), m: &Mapped(null)? >> Mapped(l)
):<!exn,!ref,!wrt> #[l,q:addr;r,b,z:int] (option_v(@(kept_v(l, 0, q), array_v(Vert?, q, RING_N)), r >= 0) | int(r)) =
    ring_map{d}{c}{MAP_KEEP,u,0,1}(gio, pc | c, x, 0u, MAP_KEEP, 0u, m)
