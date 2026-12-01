// G23/G27: statik kimligi tasiyan (indeksli) tutamaclarda da tur korunur: LAYER_LIVE kanitiyla birlikte bile olsa
// katman tutamaci (LayerId) egri (MappingId) islemine verilemez; tutamac turu kanit turunden bagimsiz denetlenir.
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(MappingId\)
staload "sys/capability.sats"
staload "canvas/layer_box.sats"
staload "canvas/layer_view.sats"
staload "draw_engine/mapping_view.sats"

fn bad{l:nat | l < LAYER_CAP}(pf: !MAP_LIVE(l) | l: LayerId(l), ms: &MapArena): float =
    minepaint_mapping_get_base_value(pf | l, ms)
