// G23/G27: firca sayisi arenanin statik indeksidir ve yalniz minepaint_brush_new artirir: bos arena (0) bir
// fircali arena (1) yerine gecmez, dolayisiyla gecerli tutamac uydurulamaz.
// modul: draw_engine
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(0\); S2Eintinf\(1\)\)
staload "draw_engine/brush_view.sats"

fn bad(): BrushArena(1) = brush_arena_new()
