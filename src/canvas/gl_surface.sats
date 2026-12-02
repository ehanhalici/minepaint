// src/canvas/gl_surface.sats
// GL KABUGU: kabuk surucusunun (canvas/dab_driver.dats) verdigi tek dab'i hedefe (MpTarget: katman + kip) GL ile
// basar. Karar ve tum hesap saftir (canvas/dab_pure.sats dab_plan: tile dikdortgeni, donusum, yelpaze renkleri);
// burasi yalniz o duz komutu GL cagrilarina cevirir. Gerceklemesi canvas/gl_surface.dats.
staload "gl/gl_io.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"
staload "draw_engine/brush_view.sats"

// Dab'i hedefe cizer. Karar saf dab_plan'dadir (canvas/dab_pure.sats DabVerdict): DabRejected (koordinat/yaricap NaN,
// tile koordinat araligi disi, asiri genis ya da sinirsiz dab) ve DabNoop (katmansiz hedef, sifira yakin yaricap)
// hicbir sey cizmez. Sonuc DONMEZ (void): libmypaint'te oldugu gibi motor durumu cizim sonucundan bagimsizdir ve
// cagiran (canvas/dab_driver.dats) karari kullanmaz; ret sicak yolda log yetkisi olmadan islemsizdir.
fun draw_dab_on(
    gio: !GL_IO | t: MpTarget,
    d: Dab,
    la: !LayerArena
):<!exn,!ref,!wrt> void = "ext#draw_dab_on"
