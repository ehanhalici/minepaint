// G09/G23/G27: firca grubu firca sayisiyla statik indekslidir (brushes/brush_group.sats BrushGroupN(n)); katalog
// yuklemesi i < n ister. Grubun disindaki indeks (dieterle: 19 firca, i = 19) derlenmez: eski calisma zamani
// ayristirmasi (catalog.dats ix_try, @(false, ...) ve atilan bool sonucu) yerine statik kisit.
// modul: brushes
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(19\)\), S2Eintinf\(19\)\)
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "draw_engine/brush_view.sats"

fn bad(b: BrushId(0), ba: !BrushArena(1)): void = catalog_apply_brush(b, GroupDieterle(), 19, ba)
