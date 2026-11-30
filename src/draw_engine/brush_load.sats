// src/draw_engine/brush_load.sats
// Katalog yukleme yuzu: brushes modulu ham int firca tutamaciyla taban degerleri ve egri eslemelerini yazar.
staload "draw_engine/setting_id.sats"
staload "draw_engine/input_id.sats"

fun draw_engine_brush_set_base_value(
    b: int,
    id: SettingId,
    v: float
): void = "ext#draw_engine_brush_set_base_value"
fun draw_engine_brush_set_mapping_n(
    b: int,
    setting: SettingId,
    input: InputId,
    n: int
): void = "ext#draw_engine_brush_set_mapping_n"
fun draw_engine_brush_set_mapping_point(
    b: int,
    setting: SettingId,
    input: InputId,
    index: int,
    x: float,
    y: float
): void = "ext#draw_engine_brush_set_mapping_point"
fun draw_engine_brush_prepare_load(b: int): void = "ext#draw_engine_brush_prepare_load"
