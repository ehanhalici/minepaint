// src/canvas/dab_driver.dats
// Firca kabugu: saf motor adimi -> GL dab cizimi dongusu (canvas/dab_driver.sats). Motor durumu cizim sonucuna
// bagli degildir; cizim sirasi ve argumanlari motorun dab dizisinin aynisidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"
staload "canvas/gl_surface.sats"
staload "canvas/dab_driver.sats"

// Onayli tek yakit (SKILL G11): hareket basina dab sayisinin olcusu yoktur; kalan dab miktari her adimda RNG ve
// esleme ciktilarindan float olarak yeniden hesaplanir (motor: minepaint_brush_motion_pending/step) ve float32'de
// sabit noktaya oturabilir. Tavan asilirsa DieFuelDab (`"site":"dab_loop"`) ile durur.
fun dab_loop{b:nat | b < BRUSH_CAP}{k:nat} .<k>. (
    pf: !BRUSH_LIVE(b), gio: !GL_IO | k: int(k),
    b: BrushId(b),
    tgt: MpTarget,
    m: Motion,
    ba: !BrushArena,
    la: !LayerArena
): Motion =
    if k > 0 then
        if minepaint_brush_motion_pending(m) then let
            val @(d, next) = minepaint_brush_motion_step(pf | b, m, ba)
            (* seen: 1 = dab islendi, 0 = yuzey dab'i reddetti (NaN / tile araligi disi koordinat; canvas/gl_surface.dats).
               libmypaint'te oldugu gibi firca durumu cizim sonucundan bagimsiz ilerler, bu yuzden bayrak kullanilmaz *)
            val _ = draw_dab_on(gio | tgt, d.x, d.y, d.radius, d.r, d.g, d.b, d.opaque, d.hardness, d.aspect, d.angle, la)
        in
            dab_loop(pf, gio | k - 1, b, tgt, next, ba, la)
        end else
            m
    else
        anth_die_flat<Motion>(DieFuelDab())

fn motion_draw{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b), gio: !GL_IO | b: BrushId(b),
    tgt: MpTarget,
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    ba: !BrushArena,
    la: !LayerArena
): void = let
    val m0 = minepaint_brush_motion_begin(pf | b, x, y, pressure, dtime, viewzoom, ba)
    val m1 = dab_loop(pf, gio | FUEL_DABS_PER_MOTION, b, tgt, m0, ba, la)
in
    minepaint_brush_motion_finish(pf | b, m1, ba)
end

implement brush_stroke_draw(pf, gio | b, tgt, x, y, pressure, dtime, viewzoom, ba, la) =
    case+ minepaint_brush_stroke_kind(pf | b, dtime, ba) of
    | StrokeRestart() => minepaint_brush_restart(pf | b, x, y, pressure, ba)
    | StrokeMotion() => motion_draw(pf, gio | b, tgt, x, y, pressure, dtime, viewzoom, ba, la)
