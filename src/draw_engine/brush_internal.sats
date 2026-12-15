// src/draw_engine/brush_internal.sats
// draw_engine modulunun ic yuzu (G24: `*_internal.*` yalniz bu modul icindir); gerceklemesi brush.dats.
// brush_live_*: n fircali arenada tipli tutamac (b < n, statik) alan cekirdek giris noktalari; draw_engine.dats
// sarmalar. Tutamac yeniden ayristirilmaz, calisma zamani "yasiyor" denetimi yoktur.
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/state_id.sats"

fun brush_live_reset{b,n:nat | b < n}(b: BrushId(b), ba: !BrushArena(n)):<!wrt> void
fun brush_live_set_base_value{b,n:nat | b < n}(
    b: BrushId(b),
    id: SettingId,
    v: float,
    ba: !BrushArena(n)
):<!wrt> void
fun brush_live_get_base_value{b,n:nat | b < n}(
    b: BrushId(b),
    id: SettingId,
    ba: !BrushArena(n)
):<!wrt> float
// Yumusatilmis (slow tracking) firca konumu: motor durumu StX/StY, dunya koordinati. Salt okuma.
fun brush_live_smoothed{b,n:nat | b < n}(b: BrushId(b), ba: !BrushArena(n)):<!wrt> @(float, float)
fun brush_live_apply_startup{b,n:nat | b < n}(b: BrushId(b), ba: !BrushArena(n)):<!wrt> void
// Saf adim arayuzu (brush_view.sats minepaint_brush_stroke_kind / restart / motion_*): etki kaniti yok.
fun brush_live_stroke_kind{b,n:nat | b < n}(
    b: BrushId(b),
    dtime: double,
    ba: !BrushArena(n)
):<!wrt> StrokeKind
fun brush_live_restart{b,n:nat | b < n}(
    b: BrushId(b),
    x: float,
    y: float,
    pressure: float,
    ba: !BrushArena(n)
):<!wrt> void
fun brush_live_motion_begin{b,n:nat | b < n}(
    b: BrushId(b),
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    step: StepTime,
    ba: !BrushArena(n)
):<!wrt> Motion
fun brush_live_motion_step{b,n:nat | b < n}(
    b: BrushId(b),
    m: Motion,
    ba: !BrushArena(n)
):<!wrt> @(Dab, Motion)
fun brush_live_motion_finish{b,n:nat | b < n}(
    b: BrushId(b),
    m: Motion,
    ba: !BrushArena(n)
):<!wrt> void
