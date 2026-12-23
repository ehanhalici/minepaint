// Baska aygitin nesnesi bu aygittan birakilamaz.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d,e:addr}{n:int}(pd: !dev_v(d, n) >> dev_v(d, n - 1) | x: Com(e, DkSrv, 1)):<!wrt> uint = com_release(pd | x)
