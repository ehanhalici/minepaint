// src/canvas/canvas.sats
// Canvas'in kanitsiz tutamacli (CanvasRef) yuzu: her cagri tek islemlik canvas_claim -> islem -> canvas_stash yapar
// (kanit uretimi canvas.dats'taki canvas_claim'dedir). Tuketiciler (window/events, ui/widgets, ui/sidebar_state) bunu
// kullanir.
staload "gl/gl_io.sats"
staload "brushes/brush_group.sats"
staload "draw_engine/brush_view.sats"

// Canvas tutamaci: SOYUT duz tip (C ABI'si int). Temsili (int(c)) yalniz sahibi canvas/canvas.dats'ta acik; firca/
// katman/egri tutamaci yerine verilmesi ve tamsayi islemi tip hatasidir (tests/negative/handle_brush_as_canvas.dats).
abst@ype CanvasId(c:int) = int
// Kanitsiz saklanan tutamac (arayuz durumu, olay dongusu).
typedef CanvasRef = [c:int] CanvasId(c)

// Canvas arenasi: canvas kayitlari ile katman, cizgi kuyrugu ve firca arenalarinin dogrusal sahibi (G25: surec omurlu
// global yok). Kabuk (app/ui.dats) acilista canvas_arena_new ile kurar (firca arenasini devralir), olay dongusu boyunca
// `!` ile odunc verir ve kapanista canvas_arena_free ile serbest birakir. Temsili yalniz canvas/canvas.dats'ta acik.
absvtype CanvasArena = ptr
fun canvas_arena_new(ba: BrushArena): CanvasArena = "ext#canvas_arena_new"
fun canvas_arena_free(ca: CanvasArena): void = "ext#canvas_arena_free"

fun cv_render(gio: !GL_IO | raw: CanvasRef, canvas_w: int, canvas_h: int, ca: !CanvasArena): void = "ext#cv_render"
fun cv_on_wheel(raw: CanvasRef, mx: int, my: int, dy: int, ca: !CanvasArena): void = "ext#cv_on_wheel"
fun cv_on_mouse_down(
    gio: !GL_IO | raw: CanvasRef,
    mx: float,
    my: float,
    btn: int,
    is_pan: int,
    pressure: float,
    now: double,
    ca: !CanvasArena
): void = "ext#cv_on_mouse_down"
fun cv_on_mouse_move(
    gio: !GL_IO | raw: CanvasRef,
    mx: float,
    my: float,
    btn: int,
    is_pan: int,
    pressure: float,
    now: double,
    ca: !CanvasArena
): void = "ext#cv_on_mouse_move"
fun cv_on_mouse_up(gio: !GL_IO | raw: CanvasRef, mx: float, my: float, btn: int, is_pan: int, ca: !CanvasArena): void = "ext#cv_on_mouse_up"
fun cv_set_brush_color(raw: CanvasRef, r: float, g: float, b: float, ca: !CanvasArena): void = "ext#cv_set_brush_color"
fun cv_set_brush_setting(raw: CanvasRef, id: int, v: float, ca: !CanvasArena): void = "ext#cv_set_brush_setting"
fun cv_apply_startup(raw: CanvasRef, ca: !CanvasArena): void = "ext#cv_apply_startup"
fun cv_apply_catalog_brush(raw: CanvasRef, g: BrushGroup, i: int, ca: !CanvasArena): void = "ext#cv_apply_catalog_brush"
fun cv_get_brush_setting(raw: CanvasRef, id: int, ca: !CanvasArena): float = "ext#cv_get_brush_setting"
