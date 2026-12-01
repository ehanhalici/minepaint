// G14/G23/G27: yeni canvas havuzun kapasitesini statik on kosul olarak ister (canvas_create: n < CANVAS_CAP = 4):
// dolu havuzda cagri derlenmez. Eski calisma zamani reti (canvas_state_create @(false, _)) ve tests/canvas/dab_limit.c'nin
// "havuz dolunca tipli ret" senaryosu bu derleme hatasina donustu.
// modul: canvas
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(4\)\)
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"
staload "draw_engine/brush_view.sats"

fn bad(b: BrushId(0), ca: !CanvasArena(4, 1) >> CanvasArena(5, 1)): CanvasId(4) =
    canvas_create(b, ca)
