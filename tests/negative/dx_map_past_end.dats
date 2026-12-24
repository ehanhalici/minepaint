// Eslenen bellegin sonrasina yazilamaz: gorunum [v, RING_N) kadardir.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{q:addr}{v:nat | v < RING_N}(room: !array_v(Vert?, q, RING_N - v) >> array_v(Vert, q, RING_N) | vs: !Verts, q: ptr(q)):<!wrt> void =
    verts_copy(room | vs, q, RING_N)
