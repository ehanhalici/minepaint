// G14/G23/G27: yeni firca arenanin kapasitesini statik on kosul olarak ister (minepaint_brush_new: n < BRUSH_CAP):
// dolu arenada (n = BRUSH_CAP = 8) cagri derlenmez. Eski calisma zamani reti (try_new @(false, n)) ve onu
// denetlemeyi unutma hatasi (eski brush_try_new_unchecked testi) temsil edilemez.
// modul: draw_engine
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(8\)\), S2Eintinf\(8\)\)
staload "draw_engine/brush_view.sats"

fn bad(ba: !BrushArena(8) >> BrushArena(9)): BrushId(8) = minepaint_brush_new(ba)
