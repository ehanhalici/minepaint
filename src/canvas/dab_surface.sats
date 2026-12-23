// src/canvas/dab_surface.sats
// DAB KABUGU: kabuk surucusunun (canvas/dab_driver.dats) verdigi tek dab'i hedefe (MpTarget: katman + kip) basar. Karar ve
// tum hesap saftir (canvas/dab_pure.sats dab_plan: tile dikdortgeni, donusum, yelpaze renkleri); burasi plandaki
// tile'lari gezer, geri al bloklarini kaydeder ve komutu cizim ara katmanina (gfx/gfx.sats gfx_dab) verir.
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/history_pure.sats"

// Dab'i hedefe cizer. Karar saf dab_plan'dadir (canvas/dab_pure.sats DabVerdict): DabRejected (koordinat/yaricap NaN,
// tile koordinat araligi disi, asiri genis ya da sinirsiz dab) ve DabNoop (katmansiz hedef, sifira yakin yaricap)
// hicbir sey cizmez. Sonuc DONMEZ (void): libmypaint'te oldugu gibi motor durumu cizim sonucundan bagimsizdir ve
// cagiran (canvas/dab_driver.dats) karari kullanmaz; ret sicak yolda log yetkisi olmadan islemsizdir.
// Geri al gecmisi: her tile'a yazmadan ONCE dab'in yazabilecegi 64x64 bloklardan bu vurusta ilk kez degisecek olanlar
// gecmise kaydedilir (canvas/history_pure.sats hist_claim; ClaimSlot ise blok gfx_patch_save ile havuza kopyalanir).
// hs gecmis defteridir (silgi ayni kancayi kullanir).
fun draw_dab_on(
    mio: !MEM_IO, gio: !GFX_IO | t: MpTarget,
    d: Dab,
    la: !LayerArena,
    hs: !Hist,
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#draw_dab_on"
