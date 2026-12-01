// src/canvas/canvas_id.sats
// SAF VERI YUZU (etki kaniti ve GL yok): canvas tutamaci. SOYUT duz tiptir (C ABI'si int); temsili (int(c)) yalniz
// sahibi canvas/canvas.dats'ta `assume` ile acilir: tamsayidan uydurulamaz, baska turdeki tutamac (BrushId) yerine
// verilemez, uzerinde tamsayi islemi yapilamaz (tests/negative/handle_*). Tutamaci yalniz canvas_create uretir ve
// gecerliligi STATIKTIR: arena CanvasArena(n, nb) iken c < n (canvas/canvas.sats CanvasIn). Katman yuvasi da bu
// tutamactir (yuva c = canvas c'nin katmani; ayri bir katman tutamac turu yoktur, canvas/layer_view.sats).
abst@ype CanvasId(c:int) = int
