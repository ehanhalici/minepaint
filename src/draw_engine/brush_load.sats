// src/draw_engine/brush_load.sats
// Katalog yukleme yuzu: brushes modulu taban degerleri ve egri eslemelerini BRUSH_LIVE kanitli firca
// tutamaciyla yazar (catalog_apply_brush tutamaci bir kez claim eder). Kanit fircanin yasadigini tasir:
// ic tarafta ayristirma ve "gecersiz tutamacta etkisiz yazma" dali yoktur.
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/input_id.sats"

fun draw_engine_brush_set_base_value{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    id: SettingId,
    v: float,
    ba: !BrushArena
): void = "ext#draw_engine_brush_set_base_value"
fun draw_engine_brush_set_mapping_n{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    setting: SettingId,
    input: InputId,
    n: int,
    ba: !BrushArena
): void = "ext#draw_engine_brush_set_mapping_n"
fun draw_engine_brush_set_mapping_point{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    setting: SettingId,
    input: InputId,
    index: int,
    x: float,
    y: float,
    ba: !BrushArena
): void = "ext#draw_engine_brush_set_mapping_point"
fun draw_engine_brush_prepare_load{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): void = "ext#draw_engine_brush_prepare_load"
