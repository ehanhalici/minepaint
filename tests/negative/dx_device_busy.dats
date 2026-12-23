// Bagli nesnesi (takas zinciri) yasayan aygit birakilamaz.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/d3d.sats"

fn bad{d,s:agz}{w,h:int}(pd: dev_v(d, 1), ps: !chain_v(s, d, 0, w, h) | d: ptr(d)):<!wrt> uint = dev_release(pd | d)
