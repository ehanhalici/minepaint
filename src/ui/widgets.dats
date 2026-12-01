// src/ui/widgets.dats
// Kenar cubugu widget'lari (renk ornekleri, ton/doygunluk secici, kaydiricilar, firca sekmeleri ve listesi,
// katlanir kenar cubugu). Katmanlar ayridir:
//   1. yerlesim ve isabet testi: SAF (durum okumaz/yazmaz, GL cagirmaz);
//   2. tiklama siniflandirma: isabet testlerinden dogrusal SidebarClick degeri (yuk tasir, ~ ile tuketilir);
//   3. durum eylemleri: UI durumunu ve firçayi gunceller;
//   4. cizim: yalniz !GL_IO ile ve yalniz durumu okur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "gl/gl_io.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

staload "sys/libc.sats"
staload "sys/text_io.sats"
staload "ui/state.dats"
staload "canvas/canvas.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "ui/slider_id.sats"
staload "ui/widget_drag.sats"
staload "ui/palette.dats"
staload "draw_engine/color.sats"
staload "ui/draw2d.sats"
staload "ui/font.dats"
staload "ui/sidebar_state.sats"
staload "ui/ui.sats"

fn f_add(a: float, b: float): float = g0float_add_float(a, b)

fn f_sub(a: float, b: float): float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float): float = g0float_mul_float(a, b)

fn f_div(a: float, b: float): float = g0float_div_float(a, b)

fn f_min(a: float, b: float): float = if g0float_lt(a, b) then a else b

fn f_max(a: float, b: float): float = if g0float_gt(a, b) then a else b

fn f_clamp(x: float, lo: float, hi: float): float = f_max(lo, f_min(hi, x))

fn f_lt(a: float, b: float): bool = g0float_lt(a, b)

fn f_gte(a: float, b: float): bool = g0float_gte(a, b)

fn d_sub(a: double, b: double): double = g0float_sub_double(a, b)

fn d_div(a: double, b: double): double = g0float_div_double(a, b)

fn d_gte(a: double, b: double): bool = g0float_gte_double(a, b)

fn d_lte(a: double, b: double): bool = g0float_lte_double(a, b)

fn d_gt(a: double, b: double): bool = g0float_gt_double(a, b)

// Kapali dikdortgen [x, x+w] x [y, y+h] isabeti.
fn in_box(mx: float, my: float, x: float, y: float, w: float, h: float): bool =
    (mx >= x) * (mx <= f_add(x, w)) * (my >= y) * (my <= f_add(y, h))

// ===================== 1. Yerlesim ve isabet testi (saf) =====================

// Renk ornegi i'nin sol ust kosesi (kenar cubugu yerel koordinati; cizimde sx eklenir).
fn swatch_origin(i: int): @(float, float) =
    @(f_add(75.0f, f_mul(g0int2float(i % 6), 27.0f)), f_add(55.0f, f_mul(g0int2float(i / 6), 25.0f)))

// Sekme t'nin sol ust kosesi.
fn tab_origin(t: int): @(float, float) =
    @(f_add(16.0f, f_mul(g0int2float(t % 4), 54.0f)), f_add(516.0f, f_mul(g0int2float(t / 4), 26.0f)))

fn slider_row_y(i: int): float = f_add(242.0f, f_mul(g0int2float(i), 30.0f))

// Ton cubugu / SV kutusu / kaydirici izinde yatay konum -> [0, 1] oran (izin disinda uca oturur: surukleme).
fn track_frac(mx: float): float = f_clamp(f_div(f_sub(mx, 20.0f), 210.0f), 0.0f, 1.0f)

fn sv_value_at(my: float): float = f_clamp(f_sub(1.0f, f_div(f_sub(my, 145.0f), 75.0f)), 0.0f, 1.0f)

fn hit_collapse(mx: float, my: float, sw: float): bool = in_box(mx, my, f_sub(sw, 40.0f), 8.0f, 32.0f, 28.0f)

fn hit_hue(mx: float, my: float): bool = in_box(mx, my, 20.0f, 115.0f, 210.0f, 20.0f)

fn hit_sv(mx: float, my: float): bool = in_box(mx, my, 20.0f, 145.0f, 210.0f, 75.0f)

fn hit_reset(mx: float, my: float): bool = in_box(mx, my, 168.0f, 492.0f, 66.0f, 22.0f)

fn hit_swatch(mx: float, my: float): @(bool, Ix(12)) = let
    fun loop{i:nat | i <= 12} .<12-i>. (i: int(i)): @(bool, Ix(12)) =
        if i < 12 then let
            val @(bx, by) = swatch_origin(i)
        in
            if in_box(mx, my, bx, by, 22.0f, 20.0f) then @(true, i) else loop(i + 1)
        end else
            @(false, 0)
in
    loop(0)
end

fn hit_slider(mx: float, my: float): @(bool, SliderId) = let
    fun loop{i:nat | i <= 8} .<8-i>. (i: int(i)): @(bool, SliderId) =
        if i < 8 then
            if in_box(mx, my, 15.0f, f_add(slider_row_y(i), 8.0f), 220.0f, 20.0f) then
                @(true, slider_id_at(i))
            else
                loop(i + 1)
        else
            @(false, SliderSize())
in
    loop(0)
end

fn hit_tab(mx: float, my: float): @(bool, BrushGroup) = let
    fun loop{t:nat | t <= 8} .<8-t>. (t: int(t)): @(bool, BrushGroup) =
        if t < 8 then let
            val @(bx, by) = tab_origin(t)
        in
            if in_box(mx, my, bx, by, 50.0f, 22.0f) then brush_group_try(t) else loop(t + 1)
        end else
            @(false, GroupClassic())
in
    loop(0)
end

// Firca listesi satiri: panel yuksekligi ph, kaydirma ve gruptaki firca sayisi n ile; bos satir isabet degil.
// float->int donusumu yalniz liste bolgesindeyken yapilir: my orada [568, ph - 8) araligindadir (NaN/tasma yok).
fn hit_brush_row(mx: float, my: float, ph: int, scroll: int, n: int): @(bool, [k:nat] int(k)) =
    if not((mx >= 16.0f) * (mx <= 234.0f) * (my >= 568.0f) * f_lt(my, g0int2float(ph - 8))) then
        @(false, 0)
    else let
        val rel = g0float2int_float_int(f_div(f_sub(my, 568.0f), 18.0f))
        val idx = airlock_int(scroll + rel)
    in
        if (rel < list_visible(ph)) * (idx >= 0) * (idx < n) then @(true, idx) else @(false, 0)
    end

fn hit_brush_window(mx: float, my: float, sh: float): bool =
    (mx >= 8.0f) * (mx <= 242.0f) * (my >= 488.0f) * f_lt(my, sh)

fn hit_floating_toggle(mx: float, my: float, win_w: float): bool =
    in_box(mx, my, f_sub(win_w, 42.0f), 10.0f, 34.0f, 30.0f)

fn hit_edge_zone(mx: float, my: float, win_w: float): bool =
    f_gte(mx, f_sub(win_w, 25.0f)) || ((mx >= f_sub(win_w, 45.0f)) * (my >= 8.0f) * (my <= 42.0f))

// Kenar uzerinde gezinme sonrasi 1 saniyelik pencere: yuzen dugme gorunur ve tiklanabilir.
fn toggle_window_open(dt: double): bool = d_gte(dt, 0.0) && d_lte(dt, 1.0)

fn toggle_alpha(dt: double): float =
    g0float2float_double_float(
        if d_gt(dt, 0.7) then
            d_div(d_sub(1.0, dt), 0.3)
        else
            1.0
    )

// ===================== 2. Tiklama siniflandirma =====================

// Tek tiklamanin hedefi; yuk tasidigi icin dogrusal (G08), apply_click ~ ile tuketir.
datavtype SidebarClick =
    | ClickNone of ()
    | ClickCollapse of ()
    | ClickSwatch of Ix(12)
    | ClickHue of float
    | ClickSv of (float, float)
    | ClickSlider of (SliderId, float)
    | ClickReset of ()
    | ClickTab of BrushGroup
    | ClickBrush of [k:nat] int(k)

// Bolgeler ayriktir; sira eski dagiticiyla aynidir (daralt, ornek, ton, SV, kaydirici, sifirla, sekme, liste).
fn classify_click(mx: float, my: float, ph: int, scroll: int, nbrush: int): SidebarClick = let
    val @(sw_ok, si) = hit_swatch(mx, my)
    val @(sl_ok, sid) = hit_slider(mx, my)
    val @(tab_ok, g) = hit_tab(mx, my)
    val @(row_ok, bi) = hit_brush_row(mx, my, ph, scroll, nbrush)
in
    if hit_collapse(mx, my, 250.0f) then
        ClickCollapse()
    else if sw_ok then
        ClickSwatch(si)
    else if hit_hue(mx, my) then
        ClickHue(track_frac(mx))
    else if hit_sv(mx, my) then
        ClickSv(track_frac(mx), sv_value_at(my))
    else if sl_ok then
        ClickSlider(sid, f_div(f_sub(mx, 20.0f), 210.0f))
    else if hit_reset(mx, my) then
        ClickReset()
    else if tab_ok then
        ClickTab(g)
    else if row_ok then
        ClickBrush(bi)
    else
        ClickNone()
end

// ===================== 3. Durum eylemleri =====================

fn set_current_rgb(canvas_ptr: CanvasRef, r: float, g: float, b: float, ca: !CanvasArena, u: &UiState): void = let
    val () = u.cur_r := r
    val () = u.cur_g := g
    val () = u.cur_b := b
in
    cv_set_brush_color(canvas_ptr, r, g, b, ca)
end

fn activate_swatch(i: Ix(12), canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = let
    val @(pr, pg, pb) = pal_get_color(i, u)
    val @(ph, ps, pv) = rgb_to_hsv(pr, pg, pb)
    val () = u.active_swatch := sel_at(i)
    val () = u.cur_h := ph
    val () = u.cur_s := ps
    val () = u.cur_v := pv
in
    set_current_rgb(canvas_ptr, pr, pg, pb, ca, u)
end

fn set_hue(h: float, canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = let
    val () = u.cur_h := h
    val @(nr, ng, nb) = hsv_to_rgb(h, u.cur_s, u.cur_v)
    val () = set_current_rgb(canvas_ptr, nr, ng, nb, ca, u)
in
    commit_swatch(u)
end

fn set_sv(s: float, v: float, canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = let
    val () = u.cur_s := s
    val () = u.cur_v := v
    val @(nr, ng, nb) = hsv_to_rgb(u.cur_h, s, v)
    val () = set_current_rgb(canvas_ptr, nr, ng, nb, ca, u)
in
    commit_swatch(u)
end

fn select_group(g: BrushGroup, u: &UiState): void = let
    val () = u.active_group := g
in
    u.brush_scroll := 0
end

fn select_brush{k:nat}(k: int(k), canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = let
    val () = cv_apply_catalog_brush(canvas_ptr, u.active_group, k, ca)
    val () = sync_sliders(canvas_ptr, ca, u)
in
    u.active_brush := sel_at(k)
end

// Siniflandirilmis tiklamayi uygular; true = tiklama kenar cubugunda tuketildi.
fn apply_click(canvas_ptr: CanvasRef, c: SidebarClick, ca: !CanvasArena, u: &UiState): bool = let
in
    case+ c of
    | ~ClickNone() => false
    | ~ClickCollapse() => (u.sidebar := SidebarHidden(); true)
    | ~ClickSwatch(i) => (activate_swatch(i, canvas_ptr, ca, u); true)
    | ~ClickHue(h) => (u.active_drag := drag_hue(); set_hue(h, canvas_ptr, ca, u); true)
    | ~ClickSv(s, v) => (u.active_drag := drag_sv(); set_sv(s, v, canvas_ptr, ca, u); true)
    | ~ClickSlider(id, pct) => (u.active_drag := drag_slider(id); slider_update_from_pct(canvas_ptr, id, pct, ca, u); true)
    | ~ClickReset() => (do_reset(canvas_ptr, ca, u); true)
    | ~ClickTab(g) => (select_group(g, u); true)
    | ~ClickBrush(k) => (select_brush(k, canvas_ptr, ca, u); true)
end

fn flag(b: bool): [r:nat | r <= 1] int(r) = if b then 1 else 0

// ===================== Olay girisleri (ui.sats) =====================

implement widgets_is_dragging(u) = let
    val d = u.active_drag
in
    case+ d.kind of
    | DragNone() => 0
    | DragHue() => 1
    | DragSv() => 1
    | DragSlider() => 1
end

implement widgets_on_mouse_up(canvas_ptr, ca, u) = let
in
    u.active_drag := drag_none()
end

implement widgets_on_mouse_down(mx, my, btn, canvas_ptr, ca, u) =
    if btn != 1 then
        0
    else let
        val c = classify_click(mx, my, u.panel_h, u.brush_scroll, brush_count(u.active_group))
    in
        flag(apply_click(canvas_ptr, c, ca, u))
    end

implement widgets_on_mouse_move(mx, my, canvas_ptr, ca, u) = let
    val d = u.active_drag
in
    case+ d.kind of
    | DragNone() => 0
    | DragHue() => (set_hue(track_frac(mx), canvas_ptr, ca, u); 1)
    | DragSv() => (set_sv(track_frac(mx), sv_value_at(my), canvas_ptr, ca, u); 1)
    | DragSlider() => (slider_update_from_pct(canvas_ptr, d.slider, f_div(f_sub(mx, 20.0f), 210.0f), ca, u); 1)
end

implement widgets_on_wheel(mx, my, dy, u) = let
    val ph = u.panel_h
in
    if hit_brush_window(mx, my, g0int2float(ph)) then let
        val n = brush_count(u.active_group)
        val () = u.brush_scroll := clamp_scroll(u.brush_scroll + dy, n, list_visible(ph))
    in
        1
    end else
        0
end

fn sidebar_is_shown(m: SidebarMode): bool =
    case+ m of
    | SidebarShown() => true
    | SidebarHidden() => false

implement widgets_sidebar_shown(u) = let
in
    sidebar_is_shown(u.sidebar)
end

implement widgets_on_edge_hover(mx, my, win_w, cur_time, u) = let
in
    if sidebar_is_shown(u.sidebar) then
        ()
    else if hit_edge_zone(mx, my, win_w) then
        u.edge_hover_time := cur_time
    else
        ()
end

implement widgets_try_click_floating_toggle(mx, my, win_w, cur_time, u) = let
    val dt = d_sub(cur_time, u.edge_hover_time)
in
    if sidebar_is_shown(u.sidebar) then
        0
    else if not(toggle_window_open(dt)) then
        0
    else if not(hit_floating_toggle(mx, my, win_w)) then
        0
    else
        (u.sidebar := SidebarShown(); 1)
end

// ===================== 4. Cizim =====================

fn format_slider_val{n:pos}(buf: !Text(n), sz: int(n), v: float): void = let
    (* seen: "%.2f" tampona sigmazsa snprintf keser ve tampon muhurlenir; yalniz gosterim metni kisalir *)
    val _ = mp_snprintf_f(buf, sz, "%.2f", g0float2float_float_double(v))
in
    ()
end

fn render_sidebar_background(gio: !GL_IO | sx: float, sy: float, sw: float, sh: float): void = let
    val () = gl_draw_rect(gio | sx, sy, sw, sh, 0.12f, 0.12f, 0.13f, 1.0f)
    val () = gl_draw_rect(gio | sx, sy, 1.0f, sh, 0.22f, 0.22f, 0.25f, 1.0f)
in
    ()
end

fn render_header_and_collapse(gio: !GL_IO | sx: float, sw: float): void = let
    val () = glPointSize(gio | 2.0f)
    val () = gl_draw_string(gio | f_add(sx, 20.0f), 20.0f, 1.5f, "MINEPAINT", 0.0f, 0.6f, 1.0f)
    val btn_x = f_sub(f_add(sx, sw), 38.0f)
    val btn_y = 10.0f
    val () = gl_draw_rect(gio | btn_x, btn_y, 28.0f, 24.0f, 0.18f, 0.18f, 0.22f, 1.0f)
    val () = gl_draw_rect_outline(gio | btn_x, btn_y, 28.0f, 24.0f, 0.35f, 0.35f, 0.40f, 1.0f)
    val () = glPointSize(gio | 1.5f)
    val () = gl_draw_string(
        gio | f_add(btn_x, 5.0f),
        f_add(btn_y, 5.0f),
        1.2f,
        ">>",
        0.80f,
        0.80f,
        0.90f
    )
    val () =
        gl_draw_rect(gio | f_add(sx, 20.0f), 42.0f, f_sub(sw, 40.0f), 1.0f, 0.2f, 0.2f, 0.22f, 1.0f)
in
    ()
end

fn render_swatch_outline_active(gio: !GL_IO | bx: float, by: float): void = let
    val t = 2.0f
    val fw = f_add(22.0f, f_mul(t, 2.0f))
    val () = gl_draw_rect(gio | f_sub(bx, t), f_sub(by, t), fw, t, 0.15f, 0.55f, 1.0f, 1.0f)
    val () = gl_draw_rect(gio | f_sub(bx, t), f_add(by, 20.0f), fw, t, 0.15f, 0.55f, 1.0f, 1.0f)
    val () = gl_draw_rect(gio | f_sub(bx, t), by, t, 20.0f, 0.15f, 0.55f, 1.0f, 1.0f)
in
    gl_draw_rect(gio | f_add(bx, 22.0f), by, t, 20.0f, 0.15f, 0.55f, 1.0f, 1.0f)
end

fn render_swatch_outline_idle(gio: !GL_IO | bx: float, by: float): void =
    gl_draw_rect_outline(gio | bx, by, 22.0f, 20.0f, 0.3f, 0.3f, 0.35f, 1.0f)

fn render_current_color(gio: !GL_IO | sx: float, u: &UiState): void = let
    val () = gl_draw_rect(gio | f_add(sx, 20.0f), 55.0f, 45.0f, 45.0f, u.cur_r, u.cur_g, u.cur_b, 1.0f)
in
    gl_draw_rect_outline(gio | f_add(sx, 20.0f), 55.0f, 45.0f, 45.0f, 0.5f, 0.5f, 0.55f, 1.0f)
end

fn render_palette_swatches(gio: !GL_IO | sx: float, u: &UiState): void = let
    val () = render_current_color(gio | sx, u)

    fun loop{i:nat | i <= 12} .<12-i>. (gio: !GL_IO | i: int(i), u: &UiState): void =
        if i < 12 then let
            val @(ox, by) = swatch_origin(i)
            val bx = f_add(sx, ox)
            val @(pr, pg, pb) = pal_get_color(i, u)
            val () = gl_draw_rect(gio | bx, by, 22.0f, 20.0f, pr, pg, pb, 1.0f)
            val () =
                if selection_is_at(u.active_swatch, i) then
                    render_swatch_outline_active(gio | bx, by)
                else
                    render_swatch_outline_idle(gio | bx, by)
        in
            loop(gio | i + 1, u)
        end else
            ()
in
    loop(gio | 0, u)
end

fn render_hue_bar(gio: !GL_IO | sx: float, bar_w: float, u: &UiState): void = let
    val hue_y = 115.0f
    val hue_h = 16.0f
    val () = glBegin(gio | GL_QUAD_STRIP)

    fun loop{i:nat | i <= 37} .<37-i>. (gio: !GL_IO | i: int(i), u: &UiState): void =
        if i <= 36 then let
            val h_val = f_div(g0int2float(i), 36.0f)
            val @(hr, hg, hb) = hsv_to_rgb(h_val, 1.0f, 1.0f)
            val vx = f_add(f_add(sx, 20.0f), f_mul(h_val, bar_w))
            val () = glColor3f(gio | hr, hg, hb)
            val () = glVertex2f(gio | vx, hue_y)
            val () = glVertex2f(gio | vx, f_add(hue_y, hue_h))
        in
            loop(gio | i + 1, u)
        end else
            ()

    val () = loop(gio | 0, u)
    val () = glEnd(gio | )
    val () =
        gl_draw_rect_outline(gio | f_add(sx, 20.0f), hue_y, bar_w, hue_h, 0.4f, 0.4f, 0.45f, 1.0f)
    val cursor_x = f_add(f_add(sx, 20.0f), f_mul(u.cur_h, bar_w))
    val () = gl_draw_rect(
        gio | f_sub(cursor_x, 2.0f),
        f_sub(hue_y, 2.0f),
        4.0f,
        f_add(hue_h, 4.0f),
        1.0f,
        1.0f,
        1.0f,
        1.0f
    )
in
    ()
end

fn render_sv_box(gio: !GL_IO | sx: float, bar_w: float, u: &UiState): void = let
    val sv_y = 145.0f
    val sv_h = 75.0f
    val @(pure_r, pure_g, pure_b) = hsv_to_rgb(u.cur_h, 1.0f, 1.0f)
    val () = glBegin(gio | GL_QUADS)
    val () = (glColor3f(gio | 1.0f, 1.0f, 1.0f); glVertex2f(gio | f_add(sx, 20.0f), sv_y))
    val () =
        (
            glColor3f(gio | pure_r, pure_g, pure_b);
            glVertex2f(gio | f_add(f_add(sx, 20.0f), bar_w), sv_y)
        )
    val () =
        (
            glColor3f(gio | 0.0f, 0.0f, 0.0f);
            glVertex2f(gio | f_add(f_add(sx, 20.0f), bar_w), f_add(sv_y, sv_h))
        )
    val () =
        (glColor3f(gio | 0.0f, 0.0f, 0.0f); glVertex2f(gio | f_add(sx, 20.0f), f_add(sv_y, sv_h)))
    val () = glEnd(gio | )
    val () =
        gl_draw_rect_outline(gio | f_add(sx, 20.0f), sv_y, bar_w, sv_h, 0.4f, 0.4f, 0.45f, 1.0f)
    val cx = f_add(f_add(sx, 20.0f), f_mul(u.cur_s, bar_w))
    val cy = f_add(sv_y, f_mul(f_sub(1.0f, u.cur_v), sv_h))
    val () = gl_draw_circle(gio | cx, cy, 4.0f, 1.0f, 1.0f, 1.0f, 1.0f)
    val () = gl_draw_circle(gio | cx, cy, 3.0f, 0.0f, 0.0f, 0.0f, 1.0f)
    val () = gl_draw_rect(gio | f_add(sx, 20.0f), 235.0f, bar_w, 1.0f, 0.2f, 0.2f, 0.22f, 1.0f)
in
    ()
end

fn render_single_slider(
    gio: !GL_IO | sx: float,
    sw: float,
    bar_w: float,
    i: int,
    id: SliderId,
    buf: !Text(16),
    u: &UiState
): void = let
    val sy_pos = slider_row_y(i)
    val lbl = slider_get_label(id, u)
    val v = slider_get_val(id, u)
    val pct = slider_get_pct(id, u)
    val () = glPointSize(gio | 1.2f)
    val () = gl_draw_string(gio | f_add(sx, 20.0f), sy_pos, 1.0f, lbl, 0.85f, 0.85f, 0.85f)
    val () = format_slider_val(buf, 16, v)
    val () =
        gl_draw_text(gio | f_sub(f_add(sx, sw), 60.0f), sy_pos, 1.0f, buf, 16, 0.6f, 0.6f, 0.65f)
    val track_y = f_add(sy_pos, 12.0f)
    val () = gl_draw_rect(gio | f_add(sx, 20.0f), track_y, bar_w, 4.0f, 0.18f, 0.18f, 0.20f, 1.0f)
    val () = gl_draw_rect(
        gio | f_add(sx, 20.0f),
        track_y,
        f_mul(pct, bar_w),
        4.0f,
        0.0f,
        0.48f,
        0.80f,
        1.0f
    )
    val thumb_x = f_add(f_add(sx, 20.0f), f_mul(pct, bar_w))
    val thumb_y = f_add(track_y, 2.0f)
    val () = gl_draw_circle(gio | thumb_x, thumb_y, 5.0f, 0.9f, 0.9f, 0.95f, 1.0f)
    val () = gl_draw_circle(gio | thumb_x, thumb_y, 3.0f, 0.0f, 0.48f, 0.80f, 1.0f)
in
    ()
end

fun render_slider_rows{i:nat | i <= 8} .<8-i>. (
    gio: !GL_IO | buf: !Text(16),
    sx: float,
    sw: float,
    bar_w: float,
    i: int(i),
    u: &UiState
): void =
    if i < 8 then let
        val () = render_single_slider(gio | sx, sw, bar_w, i, slider_id_at(i), buf, u)
    in
        render_slider_rows(gio | buf, sx, sw, bar_w, i + 1, u)
    end else
        ()

fn render_sliders_section(gio: !GL_IO | sx: float, sw: float, bar_w: float, u: &UiState): void = let
    val buf = text_new(16)
    val () = render_slider_rows(gio | buf, sx, sw, bar_w, 0, u)
in
    text_free(buf)
end

fn render_brush_panel_bg(gio: !GL_IO | sx: float, sw: float, sh: float): void = let
    val win_x = f_add(sx, 12.0f)
    val win_y = 488.0f
    val win_w = f_sub(sw, 24.0f)
    val win_h = f_sub(sh, f_add(win_y, 8.0f))
    val () = gl_draw_rect(gio | win_x, win_y, win_w, win_h, 0.10f, 0.10f, 0.11f, 1.0f)
    val () = gl_draw_rect_outline(gio | win_x, win_y, win_w, win_h, 0.28f, 0.28f, 0.32f, 1.0f)
    val () = glPointSize(gio | 1.5f)
    val () = gl_draw_string(gio | f_add(sx, 20.0f), 496.0f, 1.1f, "FIRCALAR", 0.65f, 0.65f, 0.70f)
    val rx = f_add(sx, 168.0f)
    val ry = 492.0f
    val () = gl_draw_rect(gio | rx, ry, 66.0f, 22.0f, 0.18f, 0.18f, 0.20f, 1.0f)
    val () = gl_draw_rect_outline(gio | rx, ry, 66.0f, 22.0f, 0.30f, 0.30f, 0.35f, 1.0f)
    val () =
        gl_draw_string(gio | f_add(rx, 14.0f), f_add(ry, 5.0f), 1.0f, "RESET", 0.90f, 0.90f, 0.95f)
in
    ()
end

// Sekme ve liste satirinin vurgu durumu: etkin (secili) ya da bos; renkler bu duruma gore tablodan okunur.
datatype Emphasis =
    | EmphActive
    | EmphIdle

// Sekme renkleri: dolgu, kenar, yazi.
fn tab_fill(e: Emphasis): @(float, float, float) =
    case+ e of
    | EmphActive() => @(0.0f, 0.48f, 0.80f)
    | EmphIdle() => @(0.18f, 0.18f, 0.20f)

fn tab_edge(e: Emphasis): @(float, float, float) =
    case+ e of
    | EmphActive() => @(0.3f, 0.7f, 1.0f)
    | EmphIdle() => @(0.30f, 0.30f, 0.35f)

fn tab_ink(e: Emphasis): @(float, float, float) =
    case+ e of
    | EmphActive() => @(1.0f, 1.0f, 1.0f)
    | EmphIdle() => @(0.70f, 0.70f, 0.75f)

fn render_brush_tab(gio: !GL_IO | sx: float, t: int, g: BrushGroup, u: &UiState): void = let
    val @(ox, by) = tab_origin(t)
    val bx = f_add(sx, ox)
    val e = if brush_group_to_int(u.active_group) = t then EmphActive() else EmphIdle()
    val label = tab_label(g)
    // Etiket uzunlugu tipli hava kilidinden (sinirli strlen, [k:nat]); size_t -> int daraltmasi yok.
    val txt_w = f_mul(g0int2float(airlock_cstr_len(label)), 7.0f)
    val tx = f_add(bx, f_div(f_sub(50.0f, txt_w), 2.0f))
    val @(fr, fg, fb) = tab_fill(e)
    val @(er, eg, eb) = tab_edge(e)
    val @(ir, ig, ib) = tab_ink(e)
    val () = gl_draw_rect(gio | bx, by, 50.0f, 22.0f, fr, fg, fb, 1.0f)
    val () = gl_draw_rect_outline(gio | bx, by, 50.0f, 22.0f, er, eg, eb, 1.0f)
    val () = glPointSize(gio | 1.3f)
in
    gl_draw_string(gio | tx, f_add(by, 6.0f), 1.0f, label, ir, ig, ib)
end

fn render_brush_tabs(gio: !GL_IO | sx: float, u: &UiState): void = let
    fun loop{t:nat | t <= 8} .<8-t>. (gio: !GL_IO | t: int(t), u: &UiState): void =
        if t < 8 then let
            val @(ok, g) = brush_group_try(t)
            val () = if ok then render_brush_tab(gio | sx, t, g, u) else ()
        in
            loop(gio | t + 1, u)
        end else
            ()
in
    loop(gio | 0, u)
end

fn row_ink(e: Emphasis): @(float, float, float) =
    case+ e of
    | EmphActive() => @(1.0f, 1.0f, 1.0f)
    | EmphIdle() => @(0.82f, 0.82f, 0.86f)

// Secili satirin vurgu dolgusu; bos satirda zemin cizilmez.
fn row_highlight(gio: !GL_IO | e: Emphasis, x: float, y: float): void =
    case+ e of
    | EmphActive() => gl_draw_rect(gio | x, y, 218.0f, 16.0f, 0.0f, 0.48f, 0.80f, 1.0f)
    | EmphIdle() => ()

fn render_brush_row(gio: !GL_IO | sx: float, row: int, i: int, u: &UiState): void = let
    val y = f_add(568.0f, f_mul(g0int2float(row), 18.0f))
    val bx = f_add(sx, 16.0f)
    val e = if selection_is_at(u.active_brush, i) then EmphActive() else EmphIdle()
    val () = row_highlight(gio | e, bx, y)
    val () = glPointSize(gio | 1.2f)
    val name = brush_name(u.active_group, i)
    val @(ir, ig, ib) = row_ink(e)
in
    gl_draw_string(gio | f_add(bx, 4.0f), f_add(y, 3.0f), 1.0f, name, ir, ig, ib)
end

fn render_brush_list(gio: !GL_IO | sx: float, sh: int, u: &UiState): void = let
    val nbrush = brush_count(u.active_group)
    val [v:int] vis = list_visible(sh)

    fun loop{row:nat | row <= v} .<v-row>. (gio: !GL_IO | row: int(row), u: &UiState): void =
        if row < vis then let
            val i = u.brush_scroll + row
        in
            if i < nbrush then (render_brush_row(gio | sx, row, i, u); loop(gio | row + 1, u)) else ()
        end else
            ()
in
    loop(gio | 0, u)
end

// Cizimden once: panel yuksekligini kaydeder ve kaydirmayi yeni yukseklige gore oturtur (durum guncelleme).
fn sync_panel_layout(sh: int, u: &UiState): void = let
    val () = u.panel_h := sh
in
    u.brush_scroll := clamp_scroll(u.brush_scroll, brush_count(u.active_group), list_visible(sh))
end

fn render_sidebar(gio: !GL_IO | sx: float, sy: float, sw: float, sh: int, u: &UiState): void = let
    val shf = g0int2float(sh)
    val () = glDisable(gio | GL_DEPTH_TEST)
    val () = glDisable(gio | GL_TEXTURE_2D)
    val () = glEnable(gio | GL_BLEND)
    val () = glBlendFunc(gio | GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
    val bar_w = f_sub(sw, 40.0f)
    val () = render_sidebar_background(gio | sx, sy, sw, shf)
    val () = render_header_and_collapse(gio | sx, sw)
    val () = render_palette_swatches(gio | sx, u)
    val () = render_hue_bar(gio | sx, bar_w, u)
    val () = render_sv_box(gio | sx, bar_w, u)
    val () = render_sliders_section(gio | sx, sw, bar_w, u)
    val () = render_brush_panel_bg(gio | sx, sw, shf)
    val () = render_brush_tabs(gio | sx, u)
in
    render_brush_list(gio | sx, sh, u)
end

implement widgets_render(gio | sx, sy, sw, sh, u) = let
    val () = sync_panel_layout(sh, u)
in
    render_sidebar(gio | sx, sy, sw, sh, u)
end

fn render_toggle_button(gio: !GL_IO | win_w: float, fa: float): void = let
    val bx = f_sub(win_w, 42.0f)
    val by = 10.0f
    val () = glDisable(gio | GL_DEPTH_TEST)
    val () = glDisable(gio | GL_TEXTURE_2D)
    val () = glEnable(gio | GL_BLEND)
    val () = glBlendFunc(gio | GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
    val () = gl_draw_rect(gio | bx, by, 34.0f, 30.0f, 0.12f, 0.12f, 0.15f, f_mul(0.85f, fa))
    val () = gl_draw_rect_outline(gio | bx, by, 34.0f, 30.0f, 0.0f, 0.55f, 0.95f, f_mul(0.95f, fa))
    val () = glPointSize(gio | 2.0f)
in
    gl_draw_string(gio | f_add(bx, 9.0f), f_add(by, 8.0f), 1.3f, "<<", 0.3f, 0.8f, 1.0f)
end

implement widgets_render_floating_toggle(gio | win_w, cur_time, u) = let
    val dt = d_sub(cur_time, u.edge_hover_time)
in
    if sidebar_is_shown(u.sidebar) then
        ()
    else if toggle_window_open(dt) then
        render_toggle_button(gio | win_w, toggle_alpha(dt))
    else
        ()
end
