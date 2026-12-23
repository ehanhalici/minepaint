// CPU arka ucu: yedek yokken tile alinamaz; yedek sayisi Spare(k) tipindedir (spare_pop k > 0 ister).
// modul: gfx
// beklenen: unsolved constraint: .*S2Ecst\(>\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/spare_pure.sats"

fn bad(s: !Spare(0) >> SpareAny):<!wrt> TilePx1024 = spare_pop(s)
