// G07/G25/G27: serbest birakilan canvas arenasi bir daha odunc verilemez (tutamaclar arena olmadan kullanilamaz).
// modul: app
// beklenen: linear dynamic variable \[ca\$[0-9]+\(-1\)\] is no longer available
staload "gl/gl_io.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/canvas.sats"

fn uaf(gio: !GL_IO | c: CanvasRef): void = let
    val ca = canvas_arena_new(brush_arena_new())
    val () = canvas_arena_free(ca)
in
    cv_render(gio | c, 800, 600, ca)
end
