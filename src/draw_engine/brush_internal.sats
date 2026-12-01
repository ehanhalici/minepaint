// src/draw_engine/brush_internal.sats
// draw_engine modulunun ic yuzu (G24: `*_internal.*` yalniz bu modul icindir); gerceklemesi brush.dats.
// (1) brush_live_*: yasayan fircanin tipli indeksini (b < BRUSH_CAP) alan cekirdek giris noktalari;
//     BRUSH_LIVE kaniti draw_engine.dats'ta tutulur, tutamac yeniden ayristirilmaz.
// (2) draw_engine_brush_free/get_state/set_state: C'ye acik, kanitsiz BrushRef tutamacli uclar. Tutamac
//     girisde BIR kez ayristirilir; olu/aralik disi/odunc tutamac tipli ret olarak doner (sessiz 0/etkisiz yok).
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/state_id.sats"

fun brush_live_reset{b:nat | b < BRUSH_CAP}(b: BrushId(b), ba: !BrushArena): void
fun brush_live_set_base_value{b:nat | b < BRUSH_CAP}(b: BrushId(b), id: SettingId, v: float, ba: !BrushArena): void
fun brush_live_get_base_value{b:nat | b < BRUSH_CAP}(b: BrushId(b), id: SettingId, ba: !BrushArena): float
fun brush_live_apply_startup{b:nat | b < BRUSH_CAP}(b: BrushId(b), ba: !BrushArena): void
// Saf adim arayuzu (brush_view.sats minepaint_brush_stroke_kind / restart / motion_*): etki kaniti yok.
fun brush_live_stroke_kind{b:nat | b < BRUSH_CAP}(b: BrushId(b), dtime: double, ba: !BrushArena): StrokeKind
fun brush_live_restart{b:nat | b < BRUSH_CAP}(b: BrushId(b), x: float, y: float, pressure: float, ba: !BrushArena): void
fun brush_live_motion_begin{b:nat | b < BRUSH_CAP}(
    b: BrushId(b),
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    ba: !BrushArena
): Motion
fun brush_live_motion_step{b:nat | b < BRUSH_CAP}(b: BrushId(b), m: Motion, ba: !BrushArena): @(Dab, Motion)
fun brush_live_motion_finish{b:nat | b < BRUSH_CAP}(b: BrushId(b), m: Motion, ba: !BrushArena): void

// true = firca serbest birakildi; false = tutamac olu / aralik disi / su an odunc (hicbir sey yapilmadi).
fun draw_engine_brush_free(b: BrushRef, ba: !BrushArena): bool = "ext#draw_engine_brush_free"
// @(true, deger) = yasayan fircanin durumu; @(false, 0) = tutamac olu / aralik disi (deger anlamsizdir).
fun draw_engine_brush_get_state(b: BrushRef, id: BrushState, ba: !BrushArena): @(bool, float) = "ext#draw_engine_brush_get_state"
// true = yazildi; false = tutamac olu / aralik disi (hicbir sey yazilmadi).
fun draw_engine_brush_set_state(b: BrushRef, id: BrushState, v: float, ba: !BrushArena): bool = "ext#draw_engine_brush_set_state"
