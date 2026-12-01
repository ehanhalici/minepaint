// G23/G27: ters yon: canvas tutamaci firca tutamaci isteyen yuze (canvas_create'in firca parametresi) verilemez.
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(BrushId\)
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"
staload "draw_engine/brush_view.sats"

fn bad{nb:pos}(c: CanvasId(0), ca: !CanvasArena(1, nb) >> CanvasArena(2, nb)): CanvasId(1) =
    canvas_create(c, ca)
