// Kurulan COM nesnesi birakilmadan atilamaz (dogrusal deger).
// modul: gfx
// beklenen: dynamic variable \[x.*needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}(x: Com(d, DkSrv, 1)):<!wrt> void = ()
