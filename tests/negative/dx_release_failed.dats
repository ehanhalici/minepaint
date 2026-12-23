// Kurulamamis nesne (b = 0) COM'a birakilamaz: isaretci okunmaz.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{n:int}(pd: !dev_v(d, n) >> dev_v(d, n - 1) | x: Com(d, DkSrv, 0)):<!wrt> uint = com_release(pd | x)
