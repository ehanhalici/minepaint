// src/draw_engine/brush_load.sats
// Katalog yukleme yuzu: brushes modulu taban degerleri ve egri eslemelerini tipli firca tutamaciyla (b < n,
// n fircali arena) yazar. Tutamacin yasadigi tipte: ic tarafta ayristirma ve "gecersiz tutamacta etkisiz yazma"
// dali yoktur. Egri nokta sayisi (CurveN: 0 ya da
// [2, 64]) ve nokta indeksi (PointIx: < 64) tiptedir; katalog tablolari ayni tipleri saklar.
#include "draw_engine/minepaint_types.hats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/input_id.sats"

fun draw_engine_brush_set_base_value{b,n:nat | b < n}(
    b: BrushId(b),
    id: SettingId,
    v: float,
    ba: !BrushArena(n)
):<!wrt> void = "ext#draw_engine_brush_set_base_value"
fun draw_engine_brush_set_mapping_n{b,n:nat | b < n}(
    b: BrushId(b),
    setting: SettingId,
    input: InputId,
    n: CurveN,
    ba: !BrushArena(n)
):<!wrt> void = "ext#draw_engine_brush_set_mapping_n"
fun draw_engine_brush_set_mapping_point{b,n:nat | b < n}(
    b: BrushId(b),
    setting: SettingId,
    input: InputId,
    index: PointIx,
    x: float,
    y: float,
    ba: !BrushArena(n)
):<!wrt> void = "ext#draw_engine_brush_set_mapping_point"
fun draw_engine_brush_prepare_load{b,n:nat | b < n}(
    b: BrushId(b),
    ba: !BrushArena(n)
):<!wrt> void = "ext#draw_engine_brush_prepare_load"
