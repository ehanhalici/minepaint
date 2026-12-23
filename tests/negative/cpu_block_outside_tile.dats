// CPU arka ucu: dab cekirdegi yalniz tile'in 16 x 16 blogunu alir; 17. blok sutunu tipte yoktur (tile disina yazma yok).
// modul: gfx
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(16\)\), S2Eintinf\(16\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/dab_kern_pure.sats"

fn bad(px: !TilePx1024, tx: TileCoord, ty: TileCoord, cmd: DabCmd):<!wrt> void =
    dab_tile(px, tx, ty, cmd, @{any = true, bx0 = 0, bx1 = 16, by0 = 0, by1 = 0})
