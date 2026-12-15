// G09/G27 (anlamsal denetim F1): secili firca grubuyla birlikte tasinir (ui.sats BrushSel); indeks yalniz kendi
// grubunun firca sayisiyla sinirlidir. Secimin indeksini gorunen sekmenin grubuyla (u.active_group) uygulamak -- eski
// hata: Klasik #3 secili iken Deevad sekmesine gecmek, kayit/yuklemede Deevad #3 + Klasik #3 kaydiricilari (karma
// firca) -- derlenmez: k < n(sel.grp) baska bir grubun sayisini kanitlamaz.
// modul: ui
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Evar\(k
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"

fn apply_in_view{n,nb:int}(c: CanvasIn(n), ca: !CanvasArena(n, nb), u: &UiState): void = let
    val @{grp = g, found = f, at = k} = u.brush_sel
in
    if f then cv_apply_catalog_brush(c, u.active_group, k, ca) else ()
end
