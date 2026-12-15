// T3/G27: dab'in tile'da yazdigi bloklar tile FBO pikselinde hesaplanir (FboPt: tile'in sol-alt kosesinden, y yukari;
// sys/units.sats). Dunya noktasi (WorldPt: y asagi) disk_blocks'a dogrudan verilemez: once tile ortografisiyle ayni
// donusum (canvas/tile_pure.sats world_to_fbo(tile_frame(tx, ty), p)). Eskiden y ekseni cevrimi uc yerde elle
// tutuluyordu; dunya y'si FBO y'si yerine gecseydi gecmis yanlis bloklari kaydederdi.
// modul: canvas
// beklenen: The needed term is: S2Etyrec\(flt0; npf=-1; fx=S2Ecst\(float\), fy=S2Ecst\(float\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/units.sats"
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"

fn bad(p: WorldPt, r: float):<> BlockRange = disk_blocks(p, r)
