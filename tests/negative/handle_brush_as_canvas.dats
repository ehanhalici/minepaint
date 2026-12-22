// G23/G27: tutamaclar soyut duz tiplerdir (canvas/canvas_id.sats CanvasId, draw_engine/brush_view.sats BrushId; C ABI'si
// int). Firca tutamaci canvas tutamaci isteyen yuze verilemez: eskiden ikisi de ciplak `int` idi ve bu cagri derlenirdi.
// Sayilari ayni olsa bile (firca 0 < 1 ve canvas 0 < 1) tur farklidir.
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(CanvasId\)
staload "gfx/gfx.sats"
staload "canvas/canvas.sats"
staload "draw_engine/brush_view.sats"

fn bad{nb:pos}(gio: !GFX_IO | b: BrushId(0), ca: !CanvasArena(1, nb), g: !Gfx): void =
    cv_render(gio | b, 800, 600, ca, g)
