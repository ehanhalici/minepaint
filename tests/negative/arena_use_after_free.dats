// G07/G25/G27: serbest birakilan canvas arenasi bir daha odunc verilemez (tutamaclar arena olmadan kullanilamaz).
// modul: app
// beklenen: linear dynamic variable \[ca\$[0-9]+\(-1\)\] is no longer available
staload "gfx/gfx.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"

fn uaf{nb:pos}{b:nat | b < nb}(gio: !GFX_IO | ba: BrushArena(nb), b: BrushId(b), g: !Gfx): void = let
    val ca = canvas_arena_new(ba)
    val c = canvas_create(b, ca)
    val () = canvas_arena_free(ca)
in
    cv_render(gio | c, 800, 600, ca, g)
end
