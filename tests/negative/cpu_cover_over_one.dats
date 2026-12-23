// CPU arka ucu: kapsama en cok 65536'dir (= 1); fazlasi karisimda ara degeri tasirirdi.
// modul: gfx
// beklenen: unsolved constraint: .*S2Ecst\(<=\); S2EVar\([0-9]+->S2Eintinf\(65537\)\), S2Eintinf\(65536\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "gfx_cpu/blend_pure.hats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/blend_pure.sats"

fn bad(d: TilePixel, c: Src):<> TilePixel = blend_px(d, c, 65537)
