// src/canvas/canvas.sats
// Canvas'in ham tutamacli (int) yuzu: her cagri tek islemlik canvas_claim -> islem -> canvas_stash yapar (kanit
// uretimi canvas.dats'taki canvas_claim'dedir). Tuketiciler (window/events, ui/widgets, ui/sidebar_state) bunu kullanir.
staload "gl/gl_io.sats"
staload "brushes/brush_group.sats"

fun cv_render(gio: !GL_IO | raw: int, canvas_w: int, canvas_h: int): void = "ext#cv_render"
fun cv_on_wheel(raw: int, mx: int, my: int, dy: int): void = "ext#cv_on_wheel"
fun cv_on_mouse_down(
    gio: !GL_IO | raw: int,
    mx: float,
    my: float,
    btn: int,
    is_pan: int,
    pressure: float,
    now: double
): void = "ext#cv_on_mouse_down"
fun cv_on_mouse_move(
    gio: !GL_IO | raw: int,
    mx: float,
    my: float,
    btn: int,
    is_pan: int,
    pressure: float,
    now: double
): void = "ext#cv_on_mouse_move"
fun cv_on_mouse_up(gio: !GL_IO | raw: int, mx: float, my: float, btn: int, is_pan: int): void = "ext#cv_on_mouse_up"
fun cv_set_brush_color(raw: int, r: float, g: float, b: float): void = "ext#cv_set_brush_color"
fun cv_set_brush_setting(raw: int, id: int, v: float): void = "ext#cv_set_brush_setting"
fun cv_apply_startup(raw: int): void = "ext#cv_apply_startup"
fun cv_apply_catalog_brush(raw: int, g: BrushGroup, i: int): void = "ext#cv_apply_catalog_brush"
fun cv_get_brush_setting(raw: int, id: int): float = "ext#cv_get_brush_setting"
