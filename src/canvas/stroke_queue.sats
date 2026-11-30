// src/canvas/stroke_queue.sats
// Cizgi kuyrugu (spline penceresi) yuzu: tutamac dugum arenasina int indeks; canvas.dats tarafindan surulur.
staload "gl/gl_io.sats"
staload "draw_engine/surface_target.sats"

// Kuyruk tutamaci: >= 0 bas dugum, ~1 bos kuyruk ("yok"). Parametrelerdeki ham `qh: int` ayni anlamdadir.
typedef StrokeQ = [q:int | q >= ~1] int(q)

fun stroke_queue_teleport(
    gio: !GL_IO | tgt: MpTarget,
    brush: int,
    x: float,
    y: float
): void = "ext#stroke_queue_teleport"
fun stroke_queue_start(wx: float, wy: float, pressure: float): StrokeQ = "ext#stroke_queue_start"
fun stroke_queue_step(
    gio: !GL_IO | tgt: MpTarget,
    brush: int,
    zoom: float,
    qh: int,
    wx: float,
    wy: float,
    pressure: float,
    elapsed: double
): StrokeQ = "ext#stroke_queue_step"
fun stroke_queue_finish(
    gio: !GL_IO | tgt: MpTarget,
    brush: int,
    zoom: float,
    qh: int
): void = "ext#stroke_queue_finish"
fun stroke_queue_free(qh: int): void = "ext#stroke_queue_free"
