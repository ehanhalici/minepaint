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
staload "canvas/preview_pure.sats"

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
// yetistirme yapilmaz. Pencereyi cagiran sifirlar; dab tavani sonucu doner.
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
// Vurus sonunda yumusatma yetismesi (canvas/preview_pure.sats): yumusatilmis firca konumu S (stroke_queue_finish'ten sonra)
// birakma noktasinin (rx, ry) gerisindeyse slow tracking gecici olarak 0 yapilir (stroke_queue_teleport kalibi; reset ve
// yeni vurus YOK), S'den sonraki ham noktalar ve gerekirse birakma noktasi (vurus basindan beri `t_release` s) kendi
// basinc ve sure farklariyla normal yoldan (gecmis talebi ve dab tavani gecerli, ayni gecmis kaydi) fircaya verilir ve ayar
// geri yuklenir. S zaten birakma noktasindaysa (SMOOTH = 0) hicbir sey gonderilmez. Dab tavani sonucu doner.
fun stroke_queue_catchup{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    pv: !Preview,
    rx: float,
    ry: float,
    t_release: double,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit = "ext#stroke_queue_catchup"
