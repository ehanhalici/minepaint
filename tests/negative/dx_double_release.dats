// Ayni COM nesnesi iki kez birakilamaz.
// modul: gfx
// beklenen: dynamic variable \[x.*is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d:addr}{n:int}(pd: !dev_v(d, n) >> dev_v(d, n - 2) | x: Com(d, DkSrv, 1)):<!wrt> uint = let
    val a = com_release(pd | x)
in
    com_release(pd | x)
end
