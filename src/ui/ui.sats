// src/ui/ui.sats
// ui modulunun acik yuzu: arayuz durumunun kurulumu ve kenar cubugu widget'larinin olay/cizim girisleri (window modulu surer).
// Olay girislerinin donusu 0/1 bayragidir (1 = olay kenar cubugunda tuketildi / surukleme suruyor); aralik tiptedir.
staload "gl/gl_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"

fun ui_state_new(): void = "ext#ui_state_new"

fun widgets_render(
    gio: !GL_IO | sx: float,
    sy: float,
    sw: float,
    sh: float
): void = "ext#widgets_render"
fun widgets_on_mouse_down(
    mx: float,
    my: float,
    btn: int,
    canvas_ptr: int
): [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_down"
fun widgets_on_mouse_move(
    mx: float,
    my: float,
    canvas_ptr: int
): [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_move"
fun widgets_on_mouse_up(canvas_ptr: int): void = "ext#widgets_on_mouse_up"
fun widgets_is_dragging(): [b:nat | b <= 1] int(b) = "ext#widgets_is_dragging"
fun widgets_on_wheel(mx: float, my: float, dy: int): [b:nat | b <= 1] int(b) = "ext#widgets_on_wheel"
fun widgets_sidebar_shown(): bool = "ext#widgets_sidebar_shown"
fun widgets_on_edge_hover(
    mx: float,
    my: float,
    win_w: float,
    cur_time: double
): void = "ext#widgets_on_edge_hover"
fun widgets_try_click_floating_toggle(
    mx: float,
    my: float,
    win_w: float,
    cur_time: double
): [b:nat | b <= 1] int(b) = "ext#widgets_try_click_floating_toggle"
fun widgets_render_floating_toggle(
    gio: !GL_IO | win_w: float,
    cur_time: double
): void = "ext#widgets_render_floating_toggle"
fun widgets_restore_session(
    fsio: !FS_IO, logio: !LOG_IO | canvas_ptr: int
): void = "ext#widgets_restore_session"
fun widgets_save_session(fsio: !FS_IO, logio: !LOG_IO | ): void = "ext#widgets_save_session"
