// src/ui/ui.sats
// ui modulunun acik yuzu: arayuz durumunun kurulumu ve kenar cubugu widget'larinin olay/cizim girisleri (window modulu surer).
// Olay girislerinin donusu 0/1 bayragidir (1 = olay kenar cubugunda tuketildi / surukleme suruyor); aralik tiptedir.
staload "gl/gl_io.sats"
staload "effect/need.sats"

fun ui_state_new(): void = "ext#ui_state_new"

fun widgets_render(
    gio: !GL_IO | sx: float,
    sy: float,
    sw: float,
    sh: int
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
// Oturum (G22): ui dosyaya ve gunluge dokunmaz; ihtiyacini tipli istekle bildirir, kabuk (window) yorumlar ve
// ayni turden yaniti geri verir. Yukleme retleri veri olarak doner; kabuk onlari NeedLogRejects ile kaydeder.
fun session_load_need(): Need(nk_session_read) = "ext#session_load_need"
// Donus: cikistaki kaydetme politikasi (yukleme sonucundan; effect/need.sats SavePolicy) ve yukleme retleri.
fun session_load_answer(
    a: Answer(nk_session_read),
    canvas_ptr: int
): @(SavePolicy, SessionRejects) = "ext#session_load_answer"
// Arayuz durumunu oturum satirlarina bicimler (tasma: SessionTextOverflow).
fun session_save_need(): Need(nk_session_write) = "ext#session_save_need"
fun session_save_answer(a: Answer(nk_session_write)): void = "ext#session_save_answer"
