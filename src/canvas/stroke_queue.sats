// src/canvas/stroke_queue.sats
// Cizgi kuyrugu (spline penceresi) yuzu: tutamac dugum arenasina int indeks; canvas.dats tarafindan surulur.
staload "gl/gl_io.sats"
staload "draw_engine/surface_target.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/layer_view.sats"

// Dugum arenasi kapasitesi.
#define STROKE_CAP 2048

// Kuyruk tutamaci: [0, STROKE_CAP) bas dugum, ~1 bos kuyruk ("yok"). Parametrelerdeki `qh: StrokeQ` de ayni
// anlamdadir: ~1 bos kuyruktur; negatif olmayan deger bu modulun dondurdugu yasayan bir bas dugum olmalidir
// (degilse sozlesme ihlali: belirleyici durma). Tutamac aralik tiplidir ama soyut degildir: tek tuketicisi ayni
// moduldeki canvas/canvas.dats'tir (bkz. SKILL G15 notu).
typedef StrokeQ = [q:int | q >= ~1; q < STROKE_CAP] int(q)

// Dugum arenasi dogrusal bir kayittir (G25: surec omurlu global yok): sahibi canvas arenasidir (canvas/canvas.dats);
// stroke_arena_new kurar, stroke_arena_free serbest birakir, her islem `&` ile odunc alir. Tek tuketici canvas.dats.
vtypedef StrokeArena = @{
    g_alive = arrayptr(int, STROKE_CAP),
    g_x = arrayptr(float, STROKE_CAP),
    g_y = arrayptr(float, STROKE_CAP),
    g_p = arrayptr(float, STROKE_CAP),
    g_t = arrayptr(double, STROKE_CAP),
    g_next = arrayptr(StrokeQ, STROKE_CAP),
    // Bas dugumde: kendisinden kuyruk sonuna dugum sayisi (bagli liste gezintilerinin olcusu).
    g_len = arrayptr(Nat, STROKE_CAP),
    g_fresh = int,
    g_nfree = int,
    g_free = arrayptr(natLt(STROKE_CAP), STROKE_CAP)
}

fun stroke_arena_new(): StrokeArena = "ext#stroke_arena_new"
fun stroke_arena_free(qs: StrokeArena): void = "ext#stroke_arena_free"

fun stroke_queue_teleport(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushRef,
    x: float,
    y: float,
    ba: !BrushArena,
    la: !LayerArena
): void = "ext#stroke_queue_teleport"
fun stroke_queue_start(wx: float, wy: float, pressure: float, qs: &StrokeArena): StrokeQ = "ext#stroke_queue_start"
fun stroke_queue_step(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushRef,
    zoom: float,
    qh: StrokeQ,
    wx: float,
    wy: float,
    pressure: float,
    elapsed: double,
    qs: &StrokeArena,
    ba: !BrushArena,
    la: !LayerArena
): StrokeQ = "ext#stroke_queue_step"
fun stroke_queue_finish(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushRef,
    zoom: float,
    qh: StrokeQ,
    qs: &StrokeArena,
    ba: !BrushArena,
    la: !LayerArena
): void = "ext#stroke_queue_finish"
fun stroke_queue_free(qh: StrokeQ, qs: &StrokeArena): void = "ext#stroke_queue_free"
