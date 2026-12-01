// G23/G27: katman islemleri canvas tutamacini alir (ayri katman tutamac turu yok, canvas/layer_box.sats LayerSlot):
// katman tutamaci firca (BrushId) islemine verilemez, indeksi firca arenasinin sayisindan kucuk olsa bile; tutamac
// turu indeksten bagimsiz denetlenir.
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(BrushId\)
staload "canvas/canvas_id.sats"
staload "canvas/layer_box.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/brush_view.sats"

fn bad{l,n:nat | l < n; l < LAYER_CAP}(l: CanvasId(l), ba: !BrushArena(n)): float =
    minepaint_brush_get_base_value(l, SetOpaque(), ba)
