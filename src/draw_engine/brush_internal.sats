// src/draw_engine/brush_internal.sats
// draw_engine modulunun ic yuzu (G24: `*_internal.*` yalniz bu modul icindir); gerceklemesi brush.dats.
// (1) brush_live_*: yasayan fircanin tipli indeksini (b < BRUSH_CAP) alan cekirdek giris noktalari;
//     BRUSH_LIVE kaniti draw_engine.dats'ta tutulur, tutamac yeniden ayristirilmaz.
// (2) draw_engine_brush_free/get_state/set_state: C'ye acik, kanitsiz BrushRef tutamacli uclar. Tutamac
//     girisde BIR kez ayristirilir; olu/aralik disi/odunc tutamac tipli ret olarak doner (sessiz 0/etkisiz yok).
staload "gl/gl_io.sats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/state_id.sats"
staload "draw_engine/surface_target.sats"
staload "canvas/layer_view.sats"

fun brush_live_reset{b:nat | b < BRUSH_CAP}(b: BrushId(b), ba: !BrushArena): void
fun brush_live_set_base_value{b:nat | b < BRUSH_CAP}(b: BrushId(b), id: SettingId, v: float, ba: !BrushArena): void
fun brush_live_get_base_value{b:nat | b < BRUSH_CAP}(b: BrushId(b), id: SettingId, ba: !BrushArena): float
fun brush_live_apply_startup{b:nat | b < BRUSH_CAP}(b: BrushId(b), ba: !BrushArena): void
// Donus: 1 = vurus yeniden baslatildi (dab cizilmedi), 0 = hareket islendi.
fun brush_live_stroke{b:nat | b < BRUSH_CAP}(
    gio: !GL_IO | b: BrushId(b),
    tgt: MpTarget,
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    ba: !BrushArena,
    la: !LayerArena
): [r:nat | r <= 1] int(r)

// true = firca serbest birakildi; false = tutamac olu / aralik disi / su an odunc (hicbir sey yapilmadi).
fun draw_engine_brush_free(b: BrushRef, ba: !BrushArena): bool = "ext#draw_engine_brush_free"
// @(true, deger) = yasayan fircanin durumu; @(false, 0) = tutamac olu / aralik disi (deger anlamsizdir).
fun draw_engine_brush_get_state(b: BrushRef, id: BrushState, ba: !BrushArena): @(bool, float) = "ext#draw_engine_brush_get_state"
// true = yazildi; false = tutamac olu / aralik disi (hicbir sey yazilmadi).
fun draw_engine_brush_set_state(b: BrushRef, id: BrushState, v: float, ba: !BrushArena): bool = "ext#draw_engine_brush_set_state"
