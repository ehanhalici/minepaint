// tests/ui/ui_trace.dats
// modul: ui
// Kenar cubugu GL izi testinin ATS tarafi (tests/ui/run.sh derler; senaryo tests/ui/ui_trace.c'dedir).
// Arayuz durumu bir datavtype kutusunda tutulur, C surucusu kutuyu tutamac (void *) olarak gezdirir. Kutu islemleri
// yalniz ui modulunun ACIK yuzunu (ui.sats, sidebar_state.sats) ve palette.dats'i kullanir; boylece ayni dosya
// refactor oncesi ve sonrasi agacta degismeden derlenir ve iki agacin GL izi bayt bayt karsilastirilabilir.
// GFX_IO kaniti C'de silinir: surucu kaniti uretmez, kanit tutan islevleri dogrudan cagirir (kayit eden sahte GL'e).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "gfx/gfx.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "ui/slider_id.sats"
staload "ui/ui.sats"
staload "ui/sidebar_state.sats"
staload "ui/state.sats"
staload "ui/palette.sats"

datavtype UiBox =
    UiBox of (UiState, Gfx)

extern fun uibox_new(): UiBox = "ext#uibox_new"

implement uibox_new() = UiBox(ui_state_new(), gfx_new())

extern fun uibox_free(b: UiBox): void = "ext#uibox_free"

implement uibox_free(b) = let
    val ~UiBox(u, gfx) = b
    val () = gfx_free(gfx)
in
    ui_state_free(u)
end

extern fun uibox_render(
    gio: !GFX_IO | b: !UiBox,
    sx: float,
    sy: float,
    sw: float,
    sh: int
): void = "ext#uibox_render"

implement uibox_render(gio | b, sx, sy, sw, sh) = let
    val @UiBox(u, gfx) = b
    val () = widgets_render(gio | sx, sy, sw, sh, u, gfx)
    prval () = fold@(b)
in
    ()
end

extern fun uibox_render_toggle(
    gio: !GFX_IO | b: !UiBox,
    win_w: float,
    t: double
): void = "ext#uibox_render_toggle"

implement uibox_render_toggle(gio | b, win_w, t) = let
    val @UiBox(u, gfx) = b
    val () = widgets_render_floating_toggle(gio | win_w, t, u, gfx)
    prval () = fold@(b)
in
    ()
end

extern fun uibox_mouse_down{n,nb:int}(
    b: !UiBox,
    mx: int,
    my: int,
    btn: int,
    cr: CanvasIn(n),
    ca: !CanvasArena(n, nb)
): int = "ext#uibox_mouse_down"

implement uibox_mouse_down(b, mx, my, btn, cr, ca) = let
    val @UiBox(u, gfx) = b
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val r = (
        if ok_x * ok_y then
            widgets_on_mouse_down_consumed(@{lloc = px}, @{lpos = py}, btn, cr, ca, u)
        else
            ~1
    ): int
    prval () = fold@(b)
in
    r
end

extern fun uibox_mouse_move{n,nb:int}(
    b: !UiBox,
    mx: int,
    my: int,
    cr: CanvasIn(n),
    ca: !CanvasArena(n, nb)
): int = "ext#uibox_mouse_move"

implement uibox_mouse_move(b, mx, my, cr, ca) = let
    val @UiBox(u, gfx) = b
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val r = (
        if ok_x * ok_y then
            widgets_on_mouse_move_consumed(@{lloc = px}, @{lpos = py}, cr, ca, u)
        else
            ~1
    ): int
    prval () = fold@(b)
in
    r
end

extern fun uibox_mouse_up{n,nb:int}(
    b: !UiBox,
    cr: CanvasIn(n),
    ca: !CanvasArena(n, nb)
): int = "ext#uibox_mouse_up"

implement uibox_mouse_up(b, cr, ca) = let
    val @UiBox(u, gfx) = b
    val d = widgets_is_dragging(u)
    val () = widgets_on_mouse_up(u)
    prval () = fold@(b)
in
    d
end

// Senaryonun tekerlek adimi |dy| > 1 olabilir; ui tekerlek adimini tipte [-1, 1] alir (kabuk boyle uretir). |dy| adim
// ayni yonde birer birer verilir: kaydirma konumu min(max(s + dy, 0), en_buyuk) ile ayni sonuca varir (oturtma
// monoton); donus son adimin donusudur (isabet konumu ve panel adimlar arasinda degismez).
extern fun uibox_wheel(b: !UiBox, mx: int, my: int, dy: int): int = "ext#uibox_wheel"

fun wheel_steps{k:nat | k <= 64} .<k>. (
    k: int(k),
    mx: LogLocal,
    my: LogPos,
    d: int,
    u: &UiState,
    last: int
): int =
    if k > 0 then let
        val r = widgets_on_wheel(mx, my, d, u)
    in
        wheel_steps(k - 1, mx, my, d, u, r)
    end else
        last

implement uibox_wheel(b, mx_i, my_i, dy) = let
    val @UiBox(u, gfx) = b
    val @(ok_x, mx) = screen_pos_try(mx_i)
    val @(ok_y, my) = screen_pos_try(my_i)
    val @(ok_up, up) = ix_try(dy, 65)
    val @(ok_d, sd) = screen_pos_try(dy)
    val @(ok_dn, dn) = ix_try((if ok_d then ~sd else 0): int, 65)
    val r = (
        if not(ok_x * ok_y) then
            ~1
        else if dy = 0 then
            widgets_on_wheel(@{lloc = mx}, @{lpos = my}, 0, u)
        else if ok_up then
            wheel_steps(up, @{lloc = mx}, @{lpos = my}, 1, u, 0)
        else if ok_dn then
            wheel_steps(dn, @{lloc = mx}, @{lpos = my}, ~1, u, 0)
        else
            ~1
    ): int
    prval () = fold@(b)
in
    r
end

extern fun uibox_edge_hover(
    b: !UiBox,
    mx: int,
    my: int,
    win_w: int,
    t: double
): void = "ext#uibox_edge_hover"

implement uibox_edge_hover(b, mx, my, win_w, t) = let
    val @UiBox(u, gfx) = b
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val @(ok_w, w) = screen_extent_try(win_w)
    val () =
        if ok_x * ok_y * ok_w then
            widgets_on_edge_hover(@{lpos = px}, @{lpos = py}, @{lext = w}, t, u)
        else
            ()
    prval () = fold@(b)
in
    ()
end

extern fun uibox_click_toggle(
    b: !UiBox,
    mx: int,
    my: int,
    win_w: int,
    t: double
): int = "ext#uibox_click_toggle"

implement uibox_click_toggle(b, mx, my, win_w, t) = let
    val @UiBox(u, gfx) = b
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val @(ok_w, w) = screen_extent_try(win_w)
    val r = (
        if ok_x * ok_y * ok_w then
            widgets_try_click_floating_toggle(@{lpos = px}, @{lpos = py}, @{lext = w}, t, u)
        else
            0
    ): int
    val s = widgets_sidebar_shown(u)
    prval () = fold@(b)
in
    if s then r + 2 else r
end

// Dogrudan durum yazicilari (senaryo kurulumu): renk, kaydirici, sekme, kaydirma, secimler, palet.
extern fun uibox_set_hsv(b: !UiBox, h: float, s: float, v: float): void = "ext#uibox_set_hsv"

implement uibox_set_hsv(b, h, s, v) = let
    val @UiBox(u, gfx) = b
    val () = u.cur_h := h
    val () = u.cur_s := s
    val () = u.cur_v := v
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_rgb(b: !UiBox, r: float, g: float, bl: float): void = "ext#uibox_set_rgb"

implement uibox_set_rgb(b, r, g, bl) = let
    val @UiBox(u, gfx) = b
    val () = u.cur_r := r
    val () = u.cur_g := g
    val () = u.cur_b := bl
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_slider(b: !UiBox, k: int, v: float): void = "ext#uibox_set_slider"

implement uibox_set_slider(b, k, v) = let
    val @UiBox(u, gfx) = b
    val @(ok, id) = slider_id_try(k)
    val () = if ok then slider_set_val(id, v, u) else ()
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_group(b: !UiBox, g: int): void = "ext#uibox_set_group"

implement uibox_set_group(b, g) = let
    val @UiBox(u, gfx) = b
    val @(ok, grp) = brush_group_try(g)
    val () = if ok then u.active_group := grp else ()
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_scroll(b: !UiBox, s: int): void = "ext#uibox_set_scroll"

// Kaydirma tipte ScrollPos'tur: negatif senaryo degeri 0 olarak yazilir (eski ui bir sonraki cizimde negatifi 0'a
// oturturdu; iz ayni). Tavan ustu deger senaryoda yoktur.
implement uibox_set_scroll(b, s) = let
    val @UiBox(u, gfx) = b
    val @(ok, k) = ix_try(s, BRUSH_LIST_MAX + 1)
    val sc: ScrollPos = if ok then k else 0
    val () = u.brush_scroll := sc
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_brush_sel(b: !UiBox, code: int): void = "ext#uibox_set_brush_sel"

implement uibox_set_brush_sel(b, code) = let
    val @UiBox(u, gfx) = b
    // Secim gorunen sekmenin grubunda kurulur (ui.sats BrushSel); grubun disindaki kod secimi kaldirir (eski iz:
    // indeks >= sayi hicbir karoyu vurgulamazdi; gorunen sonuc ayni).
    val @(ok, sel) = brush_sel_of_code(u.active_group, code)
    val () = u.brush_sel := sel
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_swatch_sel(b: !UiBox, code: int): void = "ext#uibox_set_swatch_sel"

implement uibox_set_swatch_sel(b, code) = let
    val @UiBox(u, gfx) = b
    val @(ok, sel) = swatch_selection_of_code(code)
    val () = if ok then u.active_swatch := sel else ()
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_pal(b: !UiBox, i: int, c: int, v: float): void = "ext#uibox_set_pal"

implement uibox_set_pal(b, i, c, v) = let
    val @UiBox(u, gfx) = b
    val @(ok_i, ri) = ix_try(i, 12)
    val @(ok_c, rc) = ix_try(c, 3)
    val () = if ok_i * ok_c then pal_set(ri, rc, v, u) else ()
    prval () = fold@(b)
in
    ()
end

extern fun uibox_set_shown(b: !UiBox, shown: bool): void = "ext#uibox_set_shown"

implement uibox_set_shown(b, shown) = let
    val @UiBox(u, gfx) = b
    val () =
        if shown then
            u.sidebar := SidebarShown()
        else
            u.sidebar := SidebarHidden()
    prval () = fold@(b)
in
    ()
end

// Okuyucular: senaryo sonrasi durumu ize yazmak icin.
extern fun uibox_scroll(b: !UiBox): int = "ext#uibox_scroll"

implement uibox_scroll(b) = let
    val @UiBox(u, gfx) = b
    val s = u.brush_scroll
    prval () = fold@(b)
in
    s
end

extern fun uibox_hsv_bits(b: !UiBox, k: int): float = "ext#uibox_hsv_bits"

implement uibox_hsv_bits(b, k) = let
    val @UiBox(u, gfx) = b
    val v = (
        if k = 0 then
            u.cur_h
        else if k = 1 then
            u.cur_s
        else if k = 2 then
            u.cur_v
        else if k = 3 then
            u.cur_r
        else if k = 4 then
            u.cur_g
        else
            u.cur_b
    ): float
    prval () = fold@(b)
in
    v
end

extern fun uibox_brush_count(g: int): int = "ext#uibox_brush_count"

implement uibox_brush_count(g) = let
    val @(ok, grp) = brush_group_try(g)
in
    if ok then brush_count(grp) else 0
end
