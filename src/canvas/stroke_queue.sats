// src/canvas/stroke_queue.sats
// Vurus kuyrugu GL KABUGU (M008): saf vurus penceresinin (canvas/stroke_pure.sats StrokeWindow; duz kayit, canvas
// kaydinda tutulur) hazir segmentlerini alt adimlar halinde fircaya verir. Pencere ve alt adim hesabi saftir; bu
// yuz yalniz fircayi (br_stroke_to) sirayla cagirir. Tek tuketici canvas/canvas.dats.
staload "gl/gl_io.sats"
staload "canvas/surface_target.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/layer_view.sats"
staload "canvas/dab_pure.sats"
staload "canvas/view_pure.sats"
staload "canvas/stroke_pure.sats"
staload "canvas/history_pure.sats"

// Vurus basi: firca isinlanir (slow tracking gecici olarak 0, sifir sureli ornek), yeni vurus baslar.
fun stroke_queue_teleport{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    x: float,
    y: float,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit = "ext#stroke_queue_teleport"
// Noktayi pencereye ekler; segment hazirsa alt adimlarini fircaya verir. Yeni pencere ve dab tavani sonucu doner.
fun stroke_queue_step{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    w: StrokeWindow,
    pt: StrokePoint,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> @(StrokeWindow, DabLimit) = "ext#stroke_queue_step"
// Vurus sonu (canvas/stroke_pure.sats stroke_window_finish): birakma noktasi ve pencerede kalan segment fircaya verilir;
// spline penceresi birakma noktasina ulasir. `inp` birakma konumunun dunya girdisi, `elapsed` birakma olayinin vurus
// basindan beri suresidir. Yumusatilmis firca konumu (slow tracking, SMOOTH) birakma noktasinin gerisinde kalabilir; ona
// stroke_queue_settle yetistirir (cagiran finish'ten sonra cagirir). Pencereyi cagiran sifirlar; dab tavani sonucu doner.
fun stroke_queue_finish{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    w: StrokeWindow,
    inp: StrokeInput,
    elapsed: double,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit = "ext#stroke_queue_finish"

// Birakmada yetisme (SPESIFIKASYON): yumusatilmis firca konumu birakma noktasina SETTLE_RADIUS (0.5 dunya pikseli,
// canvas/stroke_pure.sats settle_reached) icine girene kadar birakma noktasi sabit SETTLE_STEP_DTIME (0.016 s) adimlarla
// fircaya verilir, en cok SETTLE_MAX_STEPS adim. Zaten yetismisse (SMOOTH = 0 dahil) hic adim atilmaz. `w` finish'ten ONCE
// alinan pencere (hedef: birakma konumu, basinc: son noktanin); bos pencerede islemsiz. Dab tavani sonucu doner.
#define SETTLE_MAX_STEPS 32
#define SETTLE_STEP_DTIME 0.016
fun stroke_queue_settle{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    w: StrokeWindow,
    inp: StrokeInput,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit = "ext#stroke_queue_settle"

// Bekleme tiki girisi: stroke_queue_step ile ayni, ama motor cagrilari sirasinda dab/saniye (SetDabsPerSecond) gecici 0'dir
// (tik sentetik zamandir: durgun imlecte zamana bagli dab basilmaz; yalniz yumusatma ve spline bosalmasi cizer). Deger
// sonra geri yazilir. Hareketler (stroke_queue_step) etkilenmez. Birakma yetismesi (stroke_queue_settle) ayni kurali uygular.
fun stroke_queue_tick{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    w: StrokeWindow,
    pt: StrokePoint,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> @(StrokeWindow, DabLimit) = "ext#stroke_queue_tick"
