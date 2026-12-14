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
    | ClickHex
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
// yuk (track_frac_w/sv_value_at/track_ratio) eskisi gibi yalniz secilen kolda hesaplanir.
fn classify_click{n:nat}(
    mx: LocalPx,
    my: ScreenPos,
    sw: ScreenExtent,
    left: bool,
    ph: ScreenExtent,
    scroll: ScrollPos,
    nbrush: int(n)
):<> SidebarClick = let
    val @(sw_ok, si) = hit_swatch(mx, my)
    val @(sl_ok, sid) = hit_slider_w(mx, my, sw)
    val @(tab_ok, g) = hit_tab_w(mx, my)
    val @(row_ok, bi) = hit_brush_row_w(mx, my, ph, scroll, nbrush)
in
    if hit_collapse_w(mx, my, sw, left) then
        click_of(ClickCollapse(), si, sid, g, bi, 0.0f, 0.0f)
    else if sw_ok then
        click_of(ClickSwatch(), si, sid, g, bi, 0.0f, 0.0f)
    else if hit_hue_w(mx, my, sw) then
        click_of(ClickHue(), si, sid, g, bi, track_frac_w(mx, sw), 0.0f)
    else if hit_sv_w(mx, my, sw) then let
        val sv_s = track_frac_w(mx, sw)
    in
        click_of(ClickSv(), si, sid, g, bi, sv_s, sv_value_at(my))
    end else if sl_ok then
        click_of(ClickSlider(), si, sid, g, bi, track_ratio_w(mx, sw), 0.0f)
    else if hit_hex_w(mx, my, sw) then
        click_of(ClickHex(), si, sid, g, bi, 0.0f, 0.0f)
    else if hit_reset_w(mx, my, sw) then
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
    val c = classify_click(mx, my, 250, false, ph, scroll, nbrush)
in
    case+ c.kind of
    | ClickNone() => @(HitNone(), 0)
    | ClickCollapse() => @(HitCollapse(), 0)
    | ClickSwatch() => @(HitSwatch(), c.swatch)
    | ClickHue() => @(HitHue(), 0)
    | ClickSv() => @(HitSv(), 0)
    | ClickSlider() => @(HitSlider(), slider_id_to_int(c.slider))
    | ClickReset() => @(HitReset(), 0)
    | ClickHex() => @(HitHex(), 0)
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

fn hex_begin(dock: bool, u: &UiState):<!wrt> void = let
    val () = u.hex_edit := true
    val () = u.hex_dock := dock
    val () = u.hex_len := 0
in
    u.hex_val := 0
end

// Hex alanina tiklamak duzenlemeyi baslatir; baska her tiklama (kenar cubugunda bos yer dahil) duzenlemeyi birakir.
fn hex_kept(k: ClickKind):<> bool =
    case+ k of
    | ClickHex() => true
    | ClickNone() => false
    | ClickCollapse() => false
    | ClickSwatch() => false
    | ClickHue() => false
    | ClickSv() => false
    | ClickSlider() => false
    | ClickReset() => false
    | ClickTab() => false
    | ClickBrush() => false

// Siniflandirilmis tiklamayi uygular; true = tiklama kenar cubugunda tuketildi.
fn apply_click{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    c: SidebarClick,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    val () = if hex_kept(c.kind) then () else u.hex_edit := false
in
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
    | ClickHex() => hex_begin(true, u)
    | ClickTab() => select_group(c.group, u)
    | ClickBrush() => select_brush(c.brush, canvas_ptr, ca, u)
end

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
    | ClickHex() => true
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
    | DragBgHue() => 1
    | DragBgSv() => 1
end

implement widgets_on_mouse_up(canvas_ptr, ca, u) = let

in
    u.active_drag := drag_none()
end

// Gecerli dock durumunda (genislik, taraf, panel yuksekligi, kaydirma, gruptaki firca sayisi) basmanin hedefi.
fn click_at(mx: LocalPx, my: ScreenPos, u: &UiState):<> SidebarClick =
    classify_click(mx, my, DOCK_W, widgets_dock_left(u), u.panel_h, u.brush_scroll, brush_count(u.active_group))

implement widgets_on_mouse_down(mx, my, btn, canvas_ptr, ca, u) =
    if btn != 1 then () else apply_click(canvas_ptr, click_at(mx, my, u), ca, u)

implement widgets_on_mouse_down_consumed(mx, my, btn, canvas_ptr, ca, u) =
    if btn != 1 then
        0
    else let
        val c = click_at(mx, my, u)
        val () = apply_click(canvas_ptr, c, ca, u)
    in
        flag(click_consumed(c.kind))
    end

implement widgets_on_mouse_move(mx, my, canvas_ptr, ca, u) = let
    val d = u.active_drag
in
    case+ d.kind of
    | DragNone() => ()
    | DragHue() => set_hue(track_frac_w(mx, DOCK_W), canvas_ptr, ca, u)
    | DragSv() => set_sv(track_frac_w(mx, DOCK_W), sv_value_at(my), canvas_ptr, ca, u)
    | DragSlider() =>
        slider_update_from_pct(canvas_ptr, d.slider, track_ratio_w(mx, DOCK_W), ca, u)
    | DragBgHue() => ()
    | DragBgSv() => ()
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
// Bir tekerlek adimi bir karo SATIRI kaydirir: sutun sayisi kez ardisik tek adim (en cok 16).
fun scroll_rows{c:nat | c <= BRUSH_LIST_MAX}{v:pos | v <= LIST_VISIBLE_MAX}{s:nat | s <= BRUSH_LIST_MAX}{n:nat | n <= 16} .<n>. (
    s: int(s),
    dy: WheelStep,
    count: int(c),
    vis: int(v),
    n: int(n)
):<> [r:nat | r <= BRUSH_LIST_MAX] int(r) =
    if n = 0 then
        s
    else let
        val r = scroll_step(s, dy, count, vis)
    in
        if r <= BRUSH_LIST_MAX - 1 then scroll_rows(r, dy, count, vis, n - 1) else r
    end

fn wheel_scroll(dy: int, u: &UiState):<!wrt> void = let
    val @(ok_d, d) = wheel_step_try(dy)
in
    if ok_d then
        u.brush_scroll :=
            scroll_rows(
                u.brush_scroll,
                d,
                brush_count(u.active_group),
                list_slots(u.panel_h),
                tile_cols()
            )
    else
        note_wheel_reject(u)
end

implement widgets_on_wheel(mx, my, dy, u) = let
    val ph = u.panel_h
in
    if hit_brush_window_w(mx, my, DOCK_W, ph) then let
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
    u.brush_scroll := scroll_fit(u.brush_scroll, brush_count(u.active_group), list_slots(sh))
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

// ===================== Dock yani, ayar dugmesi ve ayarlar penceresi =====================

implement widgets_dock_left(u) =
    case+ u.dock of
    | DockLeft() => true
    | DockRight() => false

implement widgets_settings_open(u) =
    case+ u.settings of
    | SettingsOpen() => true
    | SettingsClosed() => false

implement widgets_bg_color(u) = @{r = u.bg_r, g = u.bg_g, b = u.bg_b}

// Dock genisligi sabittir: icerik (cizim, isabet testi) mantiksal DOCK_W genisligindedir; pencere yerlesimi
// (window/step_pure.dats) dock'un fiziksel genisligini (DOCK_W * q / 4) bu tek islevden okur.
implement widgets_dock_w(u) = ui_dock_px(u.scale)

implement widgets_ui_scale(u) = u.scale

implement widgets_set_ui_scale(u, q) = u.scale := q

implement widgets_settings_close(u) = let
    val () = u.settings := SettingsClosed()
    val () = u.hex_edit := false
in
    u.active_drag := drag_none()
end

// Arkaplan ton / doygunluk-deger degisimi: HSV'den RGB turetilir (firca rengine dokunulmaz).
fn set_bg_hsv(h: float, s: float, v: float, u: &UiState):<!wrt> void = let
    val () = u.bg_h := h
    val () = u.bg_s := s
    val () = u.bg_v := v
    val @(nr, ng, nb) = hsv_to_rgb(h, s, v)
    val () = u.bg_r := nr
    val () = u.bg_g := ng
in
    u.bg_b := nb
end

// Hex degeri (0xRRGGBB) arkaplana uygulanir: RGB bayttan, HSV ondan turetilir.
fn set_bg_hex(v: HexVal, u: &UiState):<!wrt> void = let
    val @(nr, ng, nb) = rgb_of_hex(v)
    val () = u.bg_r := nr
    val () = u.bg_g := ng
    val () = u.bg_b := nb
    val @(hh, ss, vv) = rgb_to_hsv(nr, ng, nb)
    // Gri (doygunluk 0) rengin tonu belirsizdir: onceki ton korunur; siyahta (deger 0) doygunluk da korunur.
    val () = u.bg_h := (if g0float_lte(ss, 0.0f) then u.bg_h else hh)
    val () = u.bg_s := (if g0float_lte(vv, 0.0f) then u.bg_s else ss)
in
    u.bg_v := vv
end

implement widgets_try_click_gear(mx, my, gx, u) =
    if widgets_sidebar_shown(u) then
        if hit_gear(mx, my, gx) then let
            val () = u.settings := SettingsOpen()
        in
            1
        end else
            0
    else
        0

// Pencere modal: basma pencerenin icinde ya da disinda olsun tuketilir (kanvasa/dock'a gitmez). Pencere disina
// basmak pencereyi kapatmaz (yalniz KAPAT dugmesi ve Esc kapatir). Hex alani disindaki her basma duzenlemeyi birakir.
implement widgets_settings_press(mx, my, win_w, win_h, u) = let
    val @(ok_w, w) = screen_extent_try(win_w)
    val @(ok_h, h) = screen_extent_try(win_h)
in
    if ok_w * ok_h then
        case+ settings_hit(mx, my, w, h, u.set_page) of
        | SetHitHex() => hex_begin(false, u)
        | SetHitNone() => u.hex_edit := false
        | SetHitPanel() => u.hex_edit := false
        | SetHitClose() => widgets_settings_close(u)
        | SetHitNav0() => (u.hex_edit := false; u.set_page := 0)
        | SetHitNav1() => (u.hex_edit := false; u.set_page := 1)
        | SetHitDockL() => (u.hex_edit := false; u.dock := DockLeft())
        | SetHitDockR() => (u.hex_edit := false; u.dock := DockRight())
        | SetHitHue() =>
            (
                u.hex_edit := false;
                u.active_drag := drag_bg_hue();
                set_bg_hsv(set_hue_frac(mx, w), u.bg_s, u.bg_v, u)
            )
        | SetHitSv() =>
            (
                u.hex_edit := false;
                u.active_drag := drag_bg_sv();
                set_bg_hsv(u.bg_h, set_sv_s(mx, w), set_sv_v(my, h), u)
            )
    else
        ()
end

implement widgets_settings_drag(mx, my, win_w, win_h, u) = let
    val @(ok_w, w) = screen_extent_try(win_w)
    val @(ok_h, h) = screen_extent_try(win_h)
in
    if ok_w * ok_h then let
        val d = u.active_drag
    in
        case+ d.kind of
        | DragBgHue() => set_bg_hsv(set_hue_frac(mx, w), u.bg_s, u.bg_v, u)
        | DragBgSv() => set_bg_hsv(u.bg_h, set_sv_s(mx, w), set_sv_v(my, h), u)
        | DragNone() => ()
        | DragHue() => ()
        | DragSv() => ()
        | DragSlider() => ()
    end else
        ()
end

// Basamak degeri: 0-9 -> 0..9, a-f -> 10..15; baska kod -1.
fn hex_digit_of(c: Ix(128)):<> [d:int | ~1 <= d; d <= 15] int(d) =
    if (c >= 48) * (c <= 57) then
        c - 48
    else if (c >= 97) * (c <= 102) then
        c - 87
    else
        ~1

fn hex_backspace(u: &UiState):<!wrt> void = let
    val n = u.hex_len
in
    if n > 0 then (u.hex_len := n - 1; u.hex_val := u.hex_val / 16) else ()
end

// Enter: duzenleme biter; 6 basamak aynen, 3 basamak #abc -> #aabbcc (2 = uygula), baska uzunluk uygulanmaz (1).
fn hex_enter(u: &UiState):<!wrt> [r:int | r == 1 || r == 2] int(r) = let
    val n = u.hex_len
    val v = u.hex_val
    val () = u.hex_edit := false
in
    if n = 6 then
        2
    else if n = 3 then let
        val r = (v / 256) mod 16
        val g = (v / 16) mod 16
        val b = v mod 16
        val () = u.hex_val := r * 17 * 65536 + g * 17 * 256 + b * 17
    in
        2
    end else
        1
end

fn hex_digit(c: Ix(128), u: &UiState):<!wrt> void = let
    val dg = hex_digit_of(c)
    val n = u.hex_len
    val v = u.hex_val
in
    if (dg >= 0) * (n < 6) * (v <= 1048575) then (u.hex_len := n + 1; u.hex_val := v * 16 + dg) else ()
end

// Hex alani klavyesi cekirdegi (yalniz duzenlenirken): 0 = tuketilmedi, 1 = tuketildi, 2 = tuketildi ve deger
// uygulanmali (u.hex_val: 0xRRGGBB; Enter 3 basamakta #abc -> #aabbcc genisletir, 6 basamakta aynen; duzenleme biter).
// 27 (Esc): duzenlemeyi birakir; 8: geri; 13: uygula; 0-9 / a-f: basamak.
fn hex_key_core(ch: int, u: &UiState):<!wrt> [r:nat | r <= 2] int(r) =
    if not(u.hex_edit) then
        0
    else let
        val @(ok, c) = ix_try(ch, 128)
    in
        if not(ok) then 1
        else if c = 27 then (u.hex_edit := false; 1)
        else if c = 8 then (hex_backspace(u); 1)
        else if c = 13 then hex_enter(u)
        else (hex_digit(c, u); 1)
    end

implement widgets_settings_key(ch, u) =
    if hex_key_core(ch, u) = 2 then set_bg_hex(u.hex_val, u) else ()

implement widgets_hex_editing(u) = u.hex_edit

implement widgets_dock_hex_editing(u) = u.hex_edit && u.hex_dock

implement widgets_hex_cancel(u) = u.hex_edit := false

// Ana renk: 0xRRGGBB -> firca rengi; HSV'si turetilir ki ton cubugu ve SV imleci tam o renge gelsin (gri / siyahta
// belirsiz ton ve doygunluk onceki degerlerini korur).
fn set_color_hex{n,nb:int}(
    v: HexVal,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    val @(nr, ng, nb2) = rgb_of_hex(v)
    val @(hh, ss, vv) = rgb_to_hsv(nr, ng, nb2)
    val () = u.cur_h := (if g0float_lte(ss, 0.0f) then u.cur_h else hh)
    val () = u.cur_s := (if g0float_lte(vv, 0.0f) then u.cur_s else ss)
    val () = u.cur_v := vv
    val () = set_current_rgb(canvas_ptr, nr, ng, nb2, ca, u)
in
    commit_swatch(u)
end

implement widgets_dock_hex_key(ch, canvas_ptr, ca, u) =
    if hex_key_core(ch, u) = 2 then set_color_hex(u.hex_val, canvas_ptr, ca, u) else ()

// ===================== Dock onbellegi (saf karar) =====================
// Anahtar: kenar cubugu sahnesinin okudugu durumun tamami (ui.sats DockKey; palet pal_snapshot_*).
fn dock_key(g: DockGeom, u: &UiState):<> DockKey =
    @{
        sx = g.sx,
        sh = g.sh,
        px0 = g.px0,
        pw = g.pw,
        ph = g.ph,
        left = widgets_dock_left(u),
        group = brush_group_to_int(u.active_group),
        brush_found = u.active_brush.found,
        brush_at = u.active_brush.at,
        scroll = u.brush_scroll,
        panel_h = u.panel_h,
        swatch_found = u.active_swatch.found,
        swatch_at = u.active_swatch.at,
        cur = @(u.cur_r, u.cur_g, u.cur_b, u.cur_h, u.cur_s, u.cur_v),
        vals = @(u.val0, u.val1, u.val2, u.val3, u.val4, u.val5, u.val6, u.val7),
        bg = @(u.bg_r, u.bg_g, u.bg_b),
        hex_edit = u.hex_edit,
        hex_dock = u.hex_dock,
        hex_len = u.hex_len,
        hex_val = u.hex_val,
        scale = u.scale
    }

// Kayan alanlar `=` ile: NaN hic esit degildir (yeniden kurulum; yanlis "ayni" yok).
fn dock_key_same(a: DockKey, b: DockKey):<> bool =
    a.sx = b.sx && a.sh = b.sh && a.px0 = b.px0 && a.pw = b.pw && a.ph = b.ph && a.left = b.left
    && a.group = b.group && a.brush_found = b.brush_found && a.brush_at = b.brush_at && a.scroll = b.scroll
    && a.panel_h = b.panel_h && a.swatch_found = b.swatch_found && a.swatch_at = b.swatch_at
    && a.cur.0 = b.cur.0 && a.cur.1 = b.cur.1 && a.cur.2 = b.cur.2 && a.cur.3 = b.cur.3 && a.cur.4 = b.cur.4
    && a.cur.5 = b.cur.5 && a.vals.0 = b.vals.0 && a.vals.1 = b.vals.1 && a.vals.2 = b.vals.2
    && a.vals.3 = b.vals.3 && a.vals.4 = b.vals.4 && a.vals.5 = b.vals.5 && a.vals.6 = b.vals.6
    && a.vals.7 = b.vals.7 && a.bg.0 = b.bg.0 && a.bg.1 = b.bg.1 && a.bg.2 = b.bg.2 && a.hex_edit = b.hex_edit
    && a.hex_dock = b.hex_dock && a.hex_len = b.hex_len && a.hex_val = b.hex_val && a.scale = b.scale

// Fiziksel dikdortgen pencerenin icinde ve doku tavaninin altinda (aksi halde onbelleksiz cizim).
fn dock_fits(g: DockGeom):<> bool =
    g.px0 >= 0 && g.px1 <= g.win_w && g.pw > 0 && g.ph > 0 && g.ph <= DOCK_TEX_MAX

fn dock_cache_of(g: DockGeom, u: &UiState):<> DockCache =
    if not(dock_fits(g)) then
        DockDirect()
    else if u.dock_tex = 0u then
        DockCreate()
    else if dock_key_same(dock_key(g, u), u.dock_seen) && pal_snapshot_same(u) then
        DockReuse()
    else
        DockRebuild()

implement widgets_dock_plan(g, u) = @{cache = dock_cache_of(g, u), g = g}

implement widgets_dock_mark(g, u) = let
    val () = u.dock_seen := dock_key(g, u)
in
    pal_snapshot_take(u)
end
