// src/canvas/dab_driver.sats
// Emirli kabuk: saf firca motorunun (draw_engine/brush_view.sats adim arayuzu) bir girdi ornegini isler ve
// urettigi her dab'i GL ile hedefe basar (canvas/dab_surface.sats draw_dab_on). Firca yolunda `!GFX_IO` tutan tek
// yer burasidir; motor etki kaniti gormez. Gerceklemesi canvas/dab_driver.dats.
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"

// Hareket basina dab tavani (SPESIFIKASYON, yakit degil): tek bir hareket (girdi ornegi) en cok
// MAX_DABS_PER_MOTION dab cizer. Motor daha fazlasini isterse hareket kesilir: motor hareketi tutarli bitirir
// (minepaint_brush_motion_finish: konum/sure durumlari hedefe oturur) ve firca yeniden baslatmaya isaretlenir
// (minepaint_brush_reset: sonraki ornek vurusu oraya yeniden oturtur, kismi dab ve durumlar temizlenir; o ornek
// dab cizmez). Sonuc LimitHit olarak doner; `LOG_IO` tutan kabuk bir kez
// {"level":"warn","event":"dab_limit","status":"rejected","reason":"max_dabs_per_motion","fallback":"truncate_motion"}
// yazar (veri canvas arenasinda birikir: canvas/canvas.sats cv_take_rejects). Tavana ulasmayan her hareket eskisiyle
// bit duzeyinde aynidir (eski surum tavanda sureci durduruyordu).
#define MAX_DABS_PER_MOTION 65536

// Ornek: yeniden baslatma (dab yok) ya da hareket (motorun istedigi her dab sirayla cizilir, tavana kadar).
fun brush_stroke_draw{b,nb:nat | b < nb}(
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
):<!exn,!ref,!wrt> DabLimit
