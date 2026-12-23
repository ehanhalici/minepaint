// CPU arka ucu: tile pikselleri pencere goruntusunun yerine gecemez (ayri kayit tipleri, ayri boyutlar).
// modul: gfx
// beklenen: the dynamic expression cannot be assigned the type \[S2Eapp\(S2Ecst\(arrayptr_vt0ype_addr_int_vtype\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/frame_pure.sats"
staload "x11/image_box.sats"

fn bad(px: !TilePx1024, c: Clip, p: XPixel):<!wrt> void = rect_fill(px, c, p)
