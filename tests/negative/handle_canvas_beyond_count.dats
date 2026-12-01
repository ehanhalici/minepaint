// G09/G23/G27: canvas arenasi sayi indekslidir (CanvasArena(n, nb) = n olusturulmus canvas); cv_* islemi c < n ister.
// Henuz olusturulmamis yuvanin tutamaci (c = n) derlenmez: eski cv_* basina calisma zamani tutamac denetiminin
// (live_canvas: c < g_count) yerini statik kisit alir.
// modul: canvas
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(1\)\), S2EVar\([0-9]+->S2Eintinf\(1\)\)
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"

fn bad{nb:int}(c: CanvasId(1), ca: !CanvasArena(1, nb)): void = cv_apply_startup(c, ca)
