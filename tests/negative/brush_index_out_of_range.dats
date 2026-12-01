// G09/G15/G27: set yukleyicisi firca indeksini tipte [0, X_N) araliginda ister (brush_sets.sats); disaridan gelen
// int catalog.dats'ta ix_try ile bir kez ayristirilir. Aralik disi sabit indeks derlenmez (classic: 35 firca).
// modul: brushes
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(35\)\)
staload "draw_engine/brush_view.sats"
staload "brushes/brush_sets.sats"

fn bad{b,n:nat | b < n}(b: BrushId(b), ba: !BrushArena(n)): void = classic_apply(b, 35, ba)
