// src/canvas/dab_driver.sats
// Emirli kabuk: saf firca motorunun (draw_engine/brush_view.sats adim arayuzu) bir girdi ornegini isler ve
// urettigi her dab'i GL ile hedefe basar (canvas/gl_surface.sats draw_dab_on). Firca yolunda `!GL_IO` tutan tek
// yer burasidir; motor etki kaniti gormez. Gerceklemesi canvas/dab_driver.dats.
staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"

// Ornek: yeniden baslatma (dab yok) ya da hareket (motorun istedigi her dab sirayla cizilir). Hareket basina
// FUEL_DABS_PER_MOTION dab tavani asilirsa `{"event":"recursion_fuel","site":"dab_loop"}` ile durur.
fun brush_stroke_draw{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b), gio: !GL_IO | b: BrushId(b),
    tgt: MpTarget,
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    ba: !BrushArena,
    la: !LayerArena
): void
