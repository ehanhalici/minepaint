// G09/G23/G27: firca arenasi sayi indekslidir (BrushArena(n) = n olusturulmus firca); islem b < n ister. Henuz
// olusturulmamis yuvanin tutamaci (b = n) derlenmez: eski "yasiyor + alinmamis" calisma zamani denetiminin (claim)
// yerini statik kisit alir.
// modul: draw_engine
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(1\)\), S2EVar\([0-9]+->S2Eintinf\(1\)\)
staload "draw_engine/brush_view.sats"

fn bad(b: BrushId(1), ba: !BrushArena(1)): void = minepaint_brush_reset(b, ba)
