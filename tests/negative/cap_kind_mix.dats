// G21/G27: CAP(tur, kimlik) turu statik indekstir: LAYER kaniti MAPPING islemine verilemez (tutamac dogru turde
// MappingId olsa bile; tutamac turu karisimi ayrica handle_*.dats testlerinde).
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(3\); S2Eintinf\(7\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "canvas/layer_view.sats"
staload "draw_engine/mapping_view.sats"

fn bad{l:nat | l < MAPPING_CAPACITY}(pf: !LAYER_LIVE(l) | l: MappingId(l), ms: &MapArena): float =
    minepaint_mapping_get_base_value(pf | l, ms)
