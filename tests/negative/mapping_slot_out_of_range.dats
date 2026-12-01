// G09/G27: egri arenasinin yuvasi tipte [0, MAPPING_CAPACITY) (MapIx); firca yuvasi x ayar ile sabit atanir
// (brush.dats map_slot), arama ve "arena dolu" dali yoktur. Kapasite disi yuva derlenmez.
// modul: draw_engine
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(520\)\)
staload "draw_engine/mapping_view.sats"

fn bad(ms: &MapArena): void = minepaint_mapping_init(520, ms)
