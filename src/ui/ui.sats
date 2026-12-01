// src/ui/ui.sats
// ui modulunun acik yuzu: arayuz durumunun kurulumu ve kenar cubugu widget'larinin olay/cizim girisleri (window modulu surer).
// Olay girislerinin donusu 0/1 bayragidir (1 = olay kenar cubugunda tuketildi / surukleme suruyor); aralik tiptedir.
staload "canvas/canvas.sats"
staload "gl/gl_io.sats"
staload "effect/need.sats"
staload "ui/widget_drag.sats"
staload "brushes/brush_group.sats"

// --- Arayuz durumu (G25: surec omurlu global yok) ---
// Secim: "yok" degeri -1 yerine tipte tasinir. Kalici durumda saklandigi icin DUZ kayittir (G08: yuklu
// kurucu her kurulumda GC'siz kutu ayirir). found = false iken at = 0'dir (tipte) ve okunmaz.
typedef Selection = [b:bool][k:nat | b || k == 0] @{found = bool(b), at = int(k)}

// Kenar çubuğu görünürlüğü
datatype SidebarMode =
      SidebarShown
    | SidebarHidden

// Kenar cubugu durumu: dogrusal duz kayit (palet arrayptr). Kabuk (app/ui.dats) yiginda `var` olarak tutar, ui
// islemlerine `&` ile odunc verir ve kapanista ui_state_free ile birakir. Alanlar ui modulunun ic durumudur; kabuk
// yalniz kurar, odunc verir ve birakir (cok dosyali modul oldugu icin tip soyut degildir).
vtypedef UiState = @{
    edge_hover_time = double,
    cur_r = float,
    cur_g = float,
    cur_b = float,
    cur_h = float,
    cur_s = float,
    cur_v = float,
    val0 = float,
    val1 = float,
    val2 = float,
    val3 = float,
    val4 = float,
    val5 = float,
    val6 = float,
    val7 = float,
    active_drag = WidgetDrag,
    active_group = BrushGroup,
    sidebar = SidebarMode,
    active_brush = Selection,
    brush_scroll = int,
    panel_h = int,
    active_swatch = Selection,
    pal = arrayptr(float, 36)
}

fun ui_state_new(): UiState = "ext#ui_state_new"
fun ui_state_free(u: UiState): void = "ext#ui_state_free"

fun widgets_render(
    gio: !GL_IO | sx: float,
    sy: float,
    sw: float,
    sh: int,
    u: &UiState
): void = "ext#widgets_render"
fun widgets_on_mouse_down(
    mx: float,
    my: float,
    btn: int,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    u: &UiState
): [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_down"
fun widgets_on_mouse_move(
    mx: float,
    my: float,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    u: &UiState
): [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_move"
fun widgets_on_mouse_up(canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = "ext#widgets_on_mouse_up"
fun widgets_is_dragging(u: &UiState): [b:nat | b <= 1] int(b) = "ext#widgets_is_dragging"
fun widgets_on_wheel(mx: float, my: float, dy: int, u: &UiState): [b:nat | b <= 1] int(b) = "ext#widgets_on_wheel"
fun widgets_sidebar_shown(u: &UiState): bool = "ext#widgets_sidebar_shown"
fun widgets_on_edge_hover(
    mx: float,
    my: float,
    win_w: float,
    cur_time: double,
    u: &UiState
): void = "ext#widgets_on_edge_hover"
fun widgets_try_click_floating_toggle(
    mx: float,
    my: float,
    win_w: float,
    cur_time: double,
    u: &UiState
): [b:nat | b <= 1] int(b) = "ext#widgets_try_click_floating_toggle"
fun widgets_render_floating_toggle(
    gio: !GL_IO | win_w: float,
    cur_time: double,
    u: &UiState
): void = "ext#widgets_render_floating_toggle"
// Oturum (G22): ui dosyaya ve gunluge dokunmaz; ihtiyacini tipli istekle bildirir, kabuk (window) yorumlar ve
// ayni turden yaniti geri verir. Yukleme retleri veri olarak doner; kabuk onlari NeedLogRejects ile kaydeder.
fun session_load_need(): Need(nk_session_read) = "ext#session_load_need"
// Donus: cikistaki kaydetme politikasi (yukleme sonucundan; effect/need.sats SavePolicy) ve yukleme retleri.
fun session_load_answer(
    a: Answer(nk_session_read),
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    u: &UiState
): @(SavePolicy, SessionRejects) = "ext#session_load_answer"
// Arayuz durumunu oturum satirlarina bicimler (tasma: SessionTextOverflow).
fun session_save_need(u: &UiState): Need(nk_session_write) = "ext#session_save_need"
fun session_save_answer(a: Answer(nk_session_write)): void = "ext#session_save_answer"
