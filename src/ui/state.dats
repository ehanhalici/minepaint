#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "brushes/brush_group.sats"
staload "ui/slider_id.sats"
staload "ui/widget_drag.sats"
staload "ui/ui.sats"

// Secim: "yok" degeri -1 yerine tipte tasinir. Kalici durumda saklandigi icin DUZ kayittir (G08: yuklu
// kurucu her kurulumda GC'siz kutu ayirir). found = false iken at = 0'dir (tipte) ve okunmaz.
typedef Selection = [b:bool][k:nat | b || k == 0] @{found = bool(b), at = int(k)}

// Kenar çubuğu görünürlüğü
datatype SidebarMode =
      SidebarShown
    | SidebarHidden

typedef UIWidgetsState = @{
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
    pal = arrayref(float, 36)
}

val g_pal = arrayref_make_elt<float>(i2sz(36), 0.0f)
val g_ui = ref<UIWidgetsState>(@{
    edge_hover_time = 0.0,
    cur_r = 0.0f,
    cur_g = 0.0f,
    cur_b = 0.0f,
    cur_h = 0.0f,
    cur_s = 0.0f,
    cur_v = 0.0f,
    val0 = 0.0f,
    val1 = 0.0f,
    val2 = 0.0f,
    val3 = 0.0f,
    val4 = 0.0f,
    val5 = 0.0f,
    val6 = 0.0f,
    val7 = 0.0f,
    active_drag = @{kind = DragNone(), slider = SliderSize()},
    active_group = GroupClassic(),
    sidebar = SidebarHidden(),
    active_brush = @{found = true, at = 0},
    brush_scroll = 0,
    panel_h = 0,
    active_swatch = @{found = true, at = 0},
    pal = g_pal
})

extern fun ui_get(): ref(UIWidgetsState) = "ext#ui_get"

implement ui_get() = g_ui

// Palet satiri i (0..11) icin RGB; 3*i + c < 36 derleme zamaninda kanitlanir.
fn pal_init_put{i:nat | i < 12}(
    p: arrayref(float, 36),
    i: int(i),
    r: float,
    g: float,
    b: float
): void = {
    val () = p[3 * i] := r
    val () = p[3 * i + 1] := g
    val () = p[3 * i + 2] := b
}

fn init_palette_colors(p: arrayref(float, 36)): void = {
    val () = pal_init_put(p, 0, 1.00f, 1.00f, 1.00f)
    val () = pal_init_put(p, 1, 0.73f, 0.73f, 0.73f)
    val () = pal_init_put(p, 2, 0.30f, 0.30f, 0.30f)
    val () = pal_init_put(p, 3, 0.00f, 0.00f, 0.00f)
    val () = pal_init_put(p, 4, 0.95f, 0.20f, 0.20f)
    val () = pal_init_put(p, 5, 1.00f, 0.55f, 0.00f)
    val () = pal_init_put(p, 6, 1.00f, 0.90f, 0.10f)
    val () = pal_init_put(p, 7, 0.20f, 0.85f, 0.30f)
    val () = pal_init_put(p, 8, 0.10f, 0.85f, 0.85f)
    val () = pal_init_put(p, 9, 0.20f, 0.45f, 0.95f)
    val () = pal_init_put(p, 10, 0.65f, 0.25f, 0.85f)
    val () = pal_init_put(p, 11, 0.55f, 0.35f, 0.20f)
}

fn ui_defaults_color(u: ref(UIWidgetsState)): void = {
    val () = u->edge_hover_time := 0.0
    val () = u->cur_r := 0.73f
    val () = u->cur_g := 0.73f
    val () = u->cur_b := 0.73f
    val () = u->cur_h := 0.0f
    val () = u->cur_s := 0.0f
    val () = u->cur_v := 0.73f
}

fn ui_defaults_sliders(u: ref(UIWidgetsState)): void = {
    val () = u->val0 := 1.2f
    val () = u->val1 := 1.0f
    val () = u->val2 := 0.1f
    val () = u->val3 := 0.0f
    val () = u->val4 := 0.0f
    val () = u->val5 := 3.0f
    val () = u->val6 := 0.0f
    val () = u->val7 := 1.0f
}

// --- Secim kuruculari ---
extern fun sel_none(): Selection = "ext#sel_none"

implement sel_none() = @{found = false, at = 0}

extern fun sel_at{k:nat}(k: int(k)): Selection = "ext#sel_at"

implement sel_at{k}(k) = @{found = true, at = k}

// --- Surukleme kuruculari ve okuyucusu (widget_drag.sats duz temsili) ---
// Kaydirici disi turlerde `slider` alanina SliderSize yazilir; alan yalniz `kind = DragSlider` dalinda okunur.
extern fun drag_none(): WidgetDrag = "ext#drag_none"

implement drag_none() = @{kind = DragNone(), slider = SliderSize()}

extern fun drag_hue(): WidgetDrag = "ext#drag_hue"

implement drag_hue() = @{kind = DragHue(), slider = SliderSize()}

extern fun drag_sv(): WidgetDrag = "ext#drag_sv"

implement drag_sv() = @{kind = DragSv(), slider = SliderSize()}

extern fun drag_slider(s: SliderId): WidgetDrag = "ext#drag_slider"

implement drag_slider(s) = @{kind = DragSlider(), slider = s}

fn ui_defaults_selection(u: ref(UIWidgetsState)): void = {
    val () = u->active_drag := drag_none()
    val () = u->active_group := GroupClassic()
    val () = u->sidebar := SidebarShown()
    val () = u->active_brush := sel_none()
    val () = u->brush_scroll := 0
    val () = u->panel_h := 0
    val () = u->active_swatch := sel_none()
}

implement ui_state_new() = let
    val () = init_palette_colors(g_pal)
    val () = ui_defaults_color(g_ui)
    val () = ui_defaults_sliders(g_ui)
in
    ui_defaults_selection(g_ui)
end

// --- Secim sinir donusumleri ---
// Dis dunya tamsayisi: ~1 = kayitli "secim yok" (selection_code'un yazdigi), [0, limit) = secim. Baska her deger
// reddedilir: @(false, _) doner, cagiran gorunur ret yazar (sessiz "secim yok"a dusurme yok).
extern fun selection_of_code(code: int, limit: int): @(bool, Selection) = "ext#selection_of_code"

implement selection_of_code(code, limit) = let
    val k = airlock_int(code)
in
    if k = ~1 then
        @(true, sel_none())
    else if k < 0 then
        @(false, sel_none())
    else if k < limit then
        @(true, sel_at(k))
    else
        @(false, sel_none())
end

extern fun selection_code(s: Selection): [r:int | r >= ~1] int(r) = "ext#selection_code"

implement selection_code(s) = if s.found then s.at else ~1

extern fun selection_is_at(s: Selection, i: int): bool = "ext#selection_is_at"

implement selection_is_at(s, i) = s.found && (s.at = i)
