// src/canvas/dab_driver.dats
// Firca kabugu (GL KABUGU, M008): saf motor adimi -> GL dab cizimi dongusu (canvas/dab_driver.sats). Motor durumu
// cizim sonucuna bagli degildir; cizim sirasi ve argumanlari motorun dab dizisinin aynisidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "canvas/dab_surface.sats"
staload "canvas/dab_driver.sats"

// Toplam fonksiyon: olcu k = kalan dab butcesi (MAX_DABS_PER_MOTION'dan baslar, her dab'da bir azalir). Bekleyen dab
// yoksa hareket tamamdir (WithinLimit); butce bittiginde hala bekleyen varsa hareket kesilir (LimitHit). Durma yok.
fun dab_loop{b,nb:nat | b < nb}{k:nat | k <= MAX_DABS_PER_MOTION} .<k>. (
    mio: !MEM_IO, gio: !GFX_IO | k: int(k),
    b: BrushId(b),
    tgt: MpTarget,
    m: Motion,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    gfx: !Gfx
):<!exn,!ref,!wrt> @(Motion, DabLimit) =
    if minepaint_brush_motion_pending(m) then
        if k > 0 then let
            val @(d, next) = minepaint_brush_motion_step(b, m, ba)
            // Cizim sonucu yoktur (dab_surface.sats draw_dab_on: void): firca durumu cizimden bagimsiz ilerler.
            val () = draw_dab_on(mio, gio | tgt, d, la, hs, gfx)
        in
            dab_loop(mio, gio | k - 1, b, tgt, next, ba, la, hs, gfx)
        end else
            @(m, LimitHit())
    else
        @(m, WithinLimit())

// Kesilen hareketten sonra firca yeniden baslatmaya isaretlenir (dab_driver.sats spesifikasyonu).
fn after_motion{b,nb:nat | b < nb}(b: BrushId(b), lim: DabLimit, ba: !BrushArena(nb)):<!wrt> void =
    case+ lim of
    | LimitHit() => minepaint_brush_reset(b, ba)
    | WithinLimit() => ()

fn motion_draw{b,nb:nat | b < nb}(
    mio: !MEM_IO, gio: !GFX_IO | b: BrushId(b),
    tgt: MpTarget,
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    step: StepTime,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    gfx: !Gfx
):<!exn,!ref,!wrt> DabLimit = let
    val m0 = minepaint_brush_motion_begin(b, x, y, pressure, dtime, viewzoom, step, ba)
    val @(m1, lim) = dab_loop(mio, gio | MAX_DABS_PER_MOTION, b, tgt, m0, ba, la, hs, gfx)
    val () = minepaint_brush_motion_finish(b, m1, ba)
    val () = after_motion(b, lim, ba)
in
    lim
end

implement brush_stroke_draw(mio, gio | b, tgt, x, y, pressure, dtime, viewzoom, step, ba, la, hs, gfx) =
    case+ minepaint_brush_stroke_kind(b, dtime, ba) of
    | StrokeRestart() => let
            val () = minepaint_brush_restart(b, x, y, pressure, ba)
        in
            WithinLimit()
        end
    | StrokeMotion() => motion_draw(mio, gio | b, tgt, x, y, pressure, dtime, viewzoom, step, ba, la, hs, gfx)
