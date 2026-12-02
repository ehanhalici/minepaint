// src/ui/widgets.dats
// Kenar cubugu widget'larinin olay islemesi (SAF: etki kaniti yok, GL cagirmaz). Katmanlar ayridir:
//   1. yerlesim ve isabet testi: ui/layout.dats (cizim sahnesiyle ayni yerlesim islevleri);
//   2. tiklama siniflandirma: isabet testlerinden duz SidebarClick kaydi (etiket + alanlar; tahsis yok);
//   3. durum eylemleri: UI durumunu ve firçayi gunceller;
//   4. cizim burada DEGIL: saf sahne ui/scene.dats, tek GL yorumlayicisi ui/render_gl.dats.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

staload "ui/state.sats"
staload "sys/screen_px.sats"
staload "canvas/canvas.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "ui/slider_id.sats"
staload "ui/widget_drag.sats"
staload "ui/palette.sats"
staload "draw_engine/color.sats"
staload "ui/sidebar_state.sats"
staload "ui/layout.sats"
staload "ui/ui.sats"

fn d_sub(a: double, b: double):<> double = g0float_sub_double(a, b)

// ===================== 2. Tiklama siniflandirma =====================

// Tek tiklamanin hedefi: DUZ kayit (tahsis yok; olay basina kutu ayrilmaz). kind hangi alanlarin anlamli oldugunu
// soyler: ClickSwatch -> swatch, ClickHue -> a (ton), ClickSv -> a, b (doygunluk, deger), ClickSlider -> slider, a
// (oran), ClickTab -> group, ClickBrush -> brush. Diger alanlar isabet testlerinin kendi (aralik ici) donusleri ya da
// 0'dir ve okunmaz.
datatype ClickKind =
    | ClickNone
    | ClickCollapse
    | ClickSwatch
    | ClickHue
    | ClickSv
    | ClickSlider
    | ClickReset
    | ClickTab
    | ClickBrush

typedef SidebarClick = @{
    kind = ClickKind,
    swatch = Ix(12),
    slider = SliderId,
    group = BrushGroup,
    brush = [k:nat] int(k),
    a = float,
    b = float
}

fn click_of(
    k: ClickKind,
    si: Ix(12),
    sid: SliderId,
    g: BrushGroup,
    bi: [k:nat] int(k),
    a: float,
    b: float
):<> SidebarClick = @{kind = k, swatch = si, slider = sid, group = g, brush = bi, a = a, b = b}

// Bolgeler ayriktir; sira eski dagiticiyla aynidir (daralt, ornek, ton, SV, kaydirici, sifirla, sekme, liste). Kayan
// yuk (track_frac/sv_value_at/track_ratio) eskisi gibi yalniz secilen kolda hesaplanir.
fn classify_click{n:nat}(
    mx: float,
    my: float,
    ph: ScreenExtent,
    scroll: ScrollPos,
    nbrush: int(n)
):<> SidebarClick = let
    val @(sw_ok, si) = hit_swatch(mx, my)
    val @(sl_ok, sid) = hit_slider(mx, my)
    val @(tab_ok, g) = hit_tab(mx, my)
    val @(row_ok, bi) = hit_brush_row(mx, my, ph, scroll, nbrush)
in
    if hit_collapse(mx, my) then
        click_of(ClickCollapse(), si, sid, g, bi, 0.0f, 0.0f)
    else if sw_ok then
        click_of(ClickSwatch(), si, sid, g, bi, 0.0f, 0.0f)
    else if hit_hue(mx, my) then
        click_of(ClickHue(), si, sid, g, bi, track_frac(mx), 0.0f)
    else if hit_sv(mx, my) then let
        val sv_s = track_frac(mx)
    in
        click_of(ClickSv(), si, sid, g, bi, sv_s, sv_value_at(my))
    end else if sl_ok then
        click_of(ClickSlider(), si, sid, g, bi, track_ratio(mx), 0.0f)
    else if hit_reset(mx, my) then
        click_of(ClickReset(), si, sid, g, bi, 0.0f, 0.0f)
    else if tab_ok then
        click_of(ClickTab(), si, sid, g, bi, 0.0f, 0.0f)
    else if row_ok then
        click_of(ClickBrush(), si, sid, g, bi, 0.0f, 0.0f)
    else
        click_of(ClickNone(), si, sid, g, bi, 0.0f, 0.0f)
end

// Teshis/test yuzu (layout.sats): siniflandirmanin hedefi ve indeksi; tiklama uygulanmaz.
implement sidebar_hit_probe(mx, my, ph, scroll, nbrush) = let
    val c = classify_click(mx, my, ph, scroll, nbrush)
in
    case+ c.kind of
    | ClickNone() => @(HitNone(), 0)
    | ClickCollapse() => @(HitCollapse(), 0)
    | ClickSwatch() => @(HitSwatch(), c.swatch)
    | ClickHue() => @(HitHue(), 0)
    | ClickSv() => @(HitSv(), 0)
    | ClickSlider() => @(HitSlider(), slider_id_to_int(c.slider))
    | ClickReset() => @(HitReset(), 0)
    | ClickTab() => @(HitTab(), brush_group_to_int(c.group))
    | ClickBrush() => @(HitBrush(), c.brush)
end

// ===================== 3. Durum eylemleri =====================

fn set_current_rgb{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    r: float,
    g: float,
    b: float,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    val () = u.cur_r := r
    val () = u.cur_g := g
    val () = u.cur_b := b
in
    cv_set_brush_color(canvas_ptr, r, g, b, ca)
end

fn activate_swatch{n,nb:int}(
    i: Ix(12),
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    val @(pr, pg, pb) = pal_get_color(i, u)
    val @(ph, ps, pv) = rgb_to_hsv(pr, pg, pb)
    val () = u.active_swatch := swatch_sel_at(i)
    val () = u.cur_h := ph
    val () = u.cur_s := ps
    val () = u.cur_v := pv
in
    set_current_rgb(canvas_ptr, pr, pg, pb, ca, u)
end

fn set_hue{n,nb:int}(
    h: float,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    val () = u.cur_h := h
    val @(nr, ng, nb) = hsv_to_rgb(h, u.cur_s, u.cur_v)
    val () = set_current_rgb(canvas_ptr, nr, ng, nb, ca, u)
in
    commit_swatch(u)
end

fn set_sv{n,nb:int}(
    s: float,
    v: float,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    val () = u.cur_s := s
    val () = u.cur_v := v
    val @(nr, ng, nb) = hsv_to_rgb(u.cur_h, s, v)
    val () = set_current_rgb(canvas_ptr, nr, ng, nb, ca, u)
in
    commit_swatch(u)
end

fn select_group(g: BrushGroup, u: &UiState):<!wrt> void = let
    val () = u.active_group := g
in
    u.brush_scroll := 0
end

// Liste satirinin indeksi (hit_brush_row: kaydirma + satir < firca sayisi) grubun sayisiyla BIR kez karsilastirilir ve
// tipli indekse (natLt(m)) donusur; katalog yuklemesi toplamdir. Karsilastirma yanlissa (siniflandirma ile ayni grup
// okundugu icin olmaz) hicbir sey degismez.
fn select_brush{n,nb:int}{k:nat}(
    k: int(k),
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    val g = u.active_group
    val cnt = brush_count(g)
in
    if k < cnt then let
        val () = cv_apply_catalog_brush(canvas_ptr, g, k, ca)
        val () = sync_sliders(canvas_ptr, ca, u)
    in
        u.active_brush := sel_at(k)
    end else
        ()
end

// Siniflandirilmis tiklamayi uygular; true = tiklama kenar cubugunda tuketildi.
fn apply_click{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    c: SidebarClick,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void =
    case+ c.kind of
    | ClickNone() => ()
    | ClickCollapse() => u.sidebar := SidebarHidden()
    | ClickSwatch() => activate_swatch(c.swatch, canvas_ptr, ca, u)
    | ClickHue() => (u.active_drag := drag_hue(); set_hue(c.a, canvas_ptr, ca, u))
    | ClickSv() => (u.active_drag := drag_sv(); set_sv(c.a, c.b, canvas_ptr, ca, u))
    | ClickSlider() =>
        (
            u.active_drag := drag_slider(c.slider);
            slider_update_from_pct(canvas_ptr, c.slider, c.a, ca, u)
        )
    | ClickReset() => do_reset(canvas_ptr, ca, u)
    | ClickTab() => select_group(c.group, u)
    | ClickBrush() => select_brush(c.brush, canvas_ptr, ca, u)

// Tiklama bir arayuz ogesine dustu mu (apply_click'in etkili kollari): saf yuklem.
fn click_consumed(k: ClickKind):<> bool =
    case+ k of
    | ClickNone() => false
    | ClickCollapse() => true
    | ClickSwatch() => true
    | ClickHue() => true
    | ClickSv() => true
    | ClickSlider() => true
    | ClickReset() => true
    | ClickTab() => true
    | ClickBrush() => true

fn flag(b: bool):<> [r:nat | r <= 1] int(r) = if b then 1 else 0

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
        ()
    else
        apply_click(
            canvas_ptr,
            classify_click(mx, my, u.panel_h, u.brush_scroll, brush_count(u.active_group)),
            ca,
            u
        )

implement widgets_on_mouse_down_consumed(mx, my, btn, canvas_ptr, ca, u) =
    if btn != 1 then
        0
    else let
        val c = classify_click(mx, my, u.panel_h, u.brush_scroll, brush_count(u.active_group))
        val () = apply_click(canvas_ptr, c, ca, u)
    in
        flag(click_consumed(c.kind))
    end

implement widgets_on_mouse_move(mx, my, canvas_ptr, ca, u) = let
    val d = u.active_drag
in
    case+ d.kind of
    | DragNone() => ()
    | DragHue() => set_hue(track_frac(mx), canvas_ptr, ca, u)
    | DragSv() => set_sv(track_frac(mx), sv_value_at(my), canvas_ptr, ca, u)
    | DragSlider() => slider_update_from_pct(canvas_ptr, d.slider, track_ratio(mx), ca, u)
end

// Surukleme suruyorduysa (hareket uygulandiysa) 1: widgets_is_dragging ile ayni yuklem, etkiden once okunur.
implement widgets_on_mouse_move_consumed(mx, my, canvas_ptr, ca, u) = let
    val dragging = widgets_is_dragging(u)
    val () = widgets_on_mouse_move(mx, my, canvas_ptr, ca, u)
in
    dragging
end

fn note_wheel_reject(u: &UiState):<!wrt> void = let
    val r = u.rejects
in
    u.rejects := @{panel_size = r.panel_size, wheel_input = true, text_clip = r.text_clip}
end

// Tekerlek adimi (kabuktan int) burada BIR kez aralik tipine ayristirilir (WheelStep); aralik disi adim listeyi
// kaydirmaz ve UiRejects.wheel_input ile raporlanir. Gruptaki firca sayisi ayristirilmaz: katalog tavani
// (catalog.sats BRUSH_GROUP_MAX) liste araligi (BRUSH_LIST_MAX) icinde oldugu cozucuye kanitlidir.
// Olay liste penceresindeyse tuketilir (1).
fn wheel_scroll(dy: int, u: &UiState):<!wrt> void = let
    val @(ok_d, d) = wheel_step_try(dy)
in
    if ok_d then
        u.brush_scroll :=
            scroll_step(u.brush_scroll, d, brush_count(u.active_group), list_visible(u.panel_h))
    else
        note_wheel_reject(u)
end

implement widgets_on_wheel(mx, my, dy, u) = let
    val ph = u.panel_h
in
    if hit_brush_window(mx, my, g0int2float(ph)) then let
        val () = wheel_scroll(dy, u)
    in
        1
    end else
        0
end

// Cizimden once (render_gl.dats widgets_render): panel yuksekligini kaydeder ve kaydirmayi yeni yukseklige gore
// oturtur (durum guncelleme; GL yok).
implement sync_panel_layout(sh, u) = let
    val () = u.panel_h := sh
in
    u.brush_scroll := scroll_fit(u.brush_scroll, brush_count(u.active_group), list_visible(sh))
end

implement panel_layout_try(sh, u) = let
    val @(ok, h) = screen_extent_try(sh)
in
    if ok then let
        val () = sync_panel_layout(h, u)
    in
        true
    end else let
        val r = u.rejects
        val () = u.rejects := @{
            panel_size = true,
            wheel_input = r.wheel_input,
            text_clip = r.text_clip
        }
    in
        false
    end
end

implement widgets_take_rejects(u) = let
    val r = u.rejects
    val () = u.rejects := ui_rejects_none()
in
    r
end

fn sidebar_is_shown(m: SidebarMode):<> bool =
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
