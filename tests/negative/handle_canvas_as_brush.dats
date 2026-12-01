// G23/G27: ters yon: canvas tutamaci firca tutamaci isteyen yuze (canvas_state_create'in firca parametresi) verilemez.
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(BrushId\)
staload "sys/capability.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"
staload "draw_engine/brush_view.sats"

fn bad(c: CanvasRef): void = let
    val (pf | h) = canvas_state_create(c)
    // seen: test yalniz yukaridaki satirin reddini bekler
    val _ = canvas_stash(pf | h)
in
    ()
end
