// G23/G27: tutamaclar soyut duz tiplerdir (canvas/canvas.sats CanvasId, draw_engine/brush_view.sats BrushId; C ABI'si
// int). Firca tutamaci canvas tutamaci isteyen yuze verilemez: eskiden ikisi de ciplak `int` idi ve bu cagri derlenirdi.
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(CanvasId\)
staload "gl/gl_io.sats"
staload "canvas/canvas.sats"
staload "draw_engine/brush_view.sats"

fn bad(gio: !GL_IO | b: BrushRef): void = cv_render(gio | b, 800, 600)
