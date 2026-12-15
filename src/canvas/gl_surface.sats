// src/canvas/gl_surface.sats
// GL KABUGU: kabuk surucusunun (canvas/dab_driver.dats) verdigi tek dab'i hedefe (MpTarget: katman + kip) GL ile
// basar. Karar ve tum hesap saftir (canvas/dab_pure.sats dab_plan: tile dikdortgeni, donusum, yelpaze renkleri);
// burasi yalniz o duz komutu GL cagrilarina cevirir. Gerceklemesi canvas/gl_surface.dats.
staload "gl/gl_io.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/history_pure.sats"
staload "sys/units.sats"

// Karisim denklemini kurar (sys/units.sats BlendEq(s, d): kurucu basina bir GL carpan cifti). Canvas'in tile ve dab
// karisiminin tek yolu budur: check_rules G35 glBlendFunc cagrisini yalniz bu gerceklemede (canvas/gl_surface.dats) ve
// arayuz yorumlayicisinda (ui/render_gl.dats) kabul eder. Denklemin kaynak/hedef kodlamasi cagiranin imzasinda
// sabitlenir (layer_view.sats layer_draw_tiles, gl_surface.dats setup_blend).
fun gl_blend{s,d:int}(gio: !GL_IO | eq: BlendEq(s, d)):<!exn,!ref,!wrt> void

// Dab'i hedefe cizer. Karar saf dab_plan'dadir (canvas/dab_pure.sats DabVerdict): DabRejected (koordinat/yaricap NaN,
// tile koordinat araligi disi, asiri genis ya da sinirsiz dab) ve DabNoop (katmansiz hedef, sifira yakin yaricap)
// hicbir sey cizmez. Sonuc DONMEZ (void): libmypaint'te oldugu gibi motor durumu cizim sonucundan bagimsizdir ve
// cagiran (canvas/dab_driver.dats) karari kullanmaz; ret sicak yolda log yetkisi olmadan islemsizdir.
// Geri al gecmisi: her tile'a yazmadan ONCE dab'in yazabilecegi 64x64 bloklardan bu vurusta ilk kez degisecek olanlar
// gecmise kaydedilir (canvas/history_pure.sats hist_claim; ClaimSlot ise blok hg'nin atlas yuvasina kopyalanir).
// hs gecmis defteri, hg GPU havuzunun GL adlaridir (silgi ayni kancayi kullanir).
fun draw_dab_on(
    gio: !GL_IO | t: MpTarget,
    d: Dab,
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> void = "ext#draw_dab_on"

// Tile'in (ya da karalama/atlas FBO'sunun) 64x64 blogunu dokuya kopyalar: src_fbo okuma FBO'su, dst_tex hedef doku,
// (dx, dy) hedefte, (sx, sy) kaynakta sol-alt kose (piksel). Donusten once FBO ve doku baglamasi 0'a doner (tile
// cizimi layer_bind_tile ile kendi FBO'sunu baglar ve doku baglamasina bakmaz).
fun gl_copy_block(
    gio: !GL_IO | src_fbo: uint,
    dst_tex: uint,
    dx: int,
    dy: int,
    sx: int,
    sy: int
):<!exn,!ref,!wrt> void = "ext#gl_copy_block"
