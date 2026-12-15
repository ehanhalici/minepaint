#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"

#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "ui/slider_id.sats"
staload "ui/widget_drag.sats"
staload "sys/buf.sats"
staload "ui/ui.sats"
staload "ui/state.sats"
staload "sys/nzfloat.sats"
staload "draw_engine/color.sats"

// UI durumu (Selection, SidebarMode, UiState) ui/ui.sats'tadir: kayit dogrusaldir (palet arrayptr) ve kabuk yiginda
// (`var`) yasar; dosya duzeyinde ref/arrayref yoktur (G25). ui_state_new kurar (palet ve iki sahne metin tamponu bir
// kez ayrilir: kare basina tahsis yok), ui_state_free hepsini birakir.

// Palet satiri i (0..11) icin RGB; 3*i + c < 36 derleme zamaninda kanitlanir.
fn pal_init_put{i:nat | i < 12}(
    p: !arrayptr(float, 36),
    i: int(i),
    r: float,
    g: float,
    b: float
):<!wrt> void = {
    val () = p[3 * i] := r
    val () = p[3 * i + 1] := g
    val () = p[3 * i + 2] := b
}

fn init_palette_colors(p: !arrayptr(float, 36)):<!wrt> void = {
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

// --- Secim kuruculari ---
implement sel_none() = @{found = false, at = 0}

implement sel_at{k}(k) = @{found = true, at = k}

// Firca secimi grubuyla (ui.sats BrushSel).
implement brush_sel_none() = @{grp = GroupClassic(), found = false, at = 0}

implement brush_sel_at{n}{k}(g, k) = @{grp = g, found = true, at = k}

implement brush_sel_of_code{n}(g, code) = let
    val k = airlock_int(code)
in
    if k = ~1 then
        @(true, brush_sel_none())
    else if k < 0 then
        @(false, brush_sel_none())
    else if k < brush_count(g) then
        @(true, brush_sel_at(g, k))
    else
        @(false, brush_sel_none())
end

implement brush_sel_shows(s, g, i) =
    s.found && (brush_group_to_int(s.grp) = brush_group_to_int(g)) && (s.at = i)

implement brush_sel_code(s) = if s.found then s.at else ~1

// Renk ornegi secimi (ui.sats SwatchSel): indeks tipte [0, 12).
implement swatch_sel_none() = @{found = false, at = 0}

// Renk ornegi secimi kurucusu: indeks tipte [0, 12).
implement swatch_sel_at{k}(k) = @{found = true, at = k}

// --- Surukleme kuruculari ve okuyucusu (widget_drag.sats duz temsili) ---
// Kaydirici disi turlerde `slider` alanina SliderSize yazilir; alan yalniz `kind = DragSlider` dalinda okunur.
implement drag_none() = @{kind = DragNone(), slider = SliderSize()}

implement drag_hue() = @{kind = DragHue(), slider = SliderSize()}

implement drag_sv() = @{kind = DragSv(), slider = SliderSize()}

implement drag_bg_hue() = @{kind = DragBgHue(), slider = SliderSize()}

implement drag_bg_sv() = @{kind = DragBgSv(), slider = SliderSize()}

implement drag_slider(s) = @{kind = DragSlider(), slider = s}

// Retsiz baslangic (ui.sats UiRejects).
implement ui_rejects_none() = @{panel_size = false, wheel_input = false, text_clip = false}

// Oturumdan hicbir kaydirici satiri okunmadi (F4).
fn slider_loads_none():<> SliderLoads = uchar_of_byte(0)

// Baslangic degerleri eski ui_state_new (ui_defaults_color/sliders/selection + init_palette_colors) ile aynidir.
// Oturumun yazdigi alanlarin baslangic degerleri (ui.sats ui_session_defaults): tek kaynak.
implement ui_session_defaults(u) = let
    val () = init_palette_colors(u.pal)
    val () = u.cur_r := 0.73f
    val () = u.cur_g := 0.73f
    val () = u.cur_b := 0.73f
    val () = u.val0 := 1.2f
    val () = u.val1 := 1.0f
    val () = u.val2 := 0.1f
    val () = u.val3 := 0.0f
    val () = u.val4 := 0.0f
    val () = u.val5 := 3.0f
    val () = u.val6 := 0.0f
    val () = u.val7 := 1.0f
    val () = u.dock := DockRight()
    val () = u.bg_r := 0.07f
    val () = u.bg_g := 0.07f
    val () = u.bg_b := 0.07f
    val () = u.bg_h := 0.0f
    val () = u.bg_s := 0.0f
    val () = u.bg_v := 0.07f
    val () = u.active_group := GroupClassic()
    val () = u.brush_sel := brush_sel_none()
    val () = u.saved_brush := sel_none()
    val () = u.sl_load := slider_loads_none()
    val () = u.brush_scroll := 0
in
    u.active_swatch := swatch_sel_none()
end

// Dock onbellegi baslangic anahtari: doku adi 0 iken okunmaz (ilk kare her zaman yeniden kurar); degerleri anlamsizdir.
fn dock_key0(f: float, i: int):<> DockKey =
    @{
        sx = f,
        sh = i,
        px0 = i,
        pw = i,
        ph = i,
        left = false,
        group = i,
        brush_found = false,
        brush_at = i,
        scroll = i,
        panel_h = i,
        swatch_found = false,
        swatch_at = i,
        cur = @(f, f, f, f, f, f),
        vals = @(f, f, f, f, f, f, f, f),
        bg = @(f, f, f),
        hex_edit = false,
        hex_dock = false,
        hex_len = i,
        hex_val = i,
        scale = i
    }

// 36 kanallik bos palet (12 renk x 3); UiState.pal ve dock onbelleginin kopyasi (dock_pal).
fn pal_new():<!wrt> arrayptr(float, 36) = arrayptr_make_elt<float>(i2sz(36), 0.0f)

// Oturum alanlari once sifir/bos kurulur, sonra ui_session_defaults ile baslangic degerlerine getirilir (eski
// ui_state_new ile ayni sonuc; okuma hatasinin geri alinmasiyla ayni kaynak).
implement ui_state_new() = let
    var u: UiState = @{
        edge_hover_time = 0.0,
        cur_r = 0.0f,
        cur_g = 0.0f,
        cur_b = 0.0f,
        cur_h = 0.0f,
        cur_s = 0.0f,
        cur_v = 0.73f,
        val0 = 0.0f,
        val1 = 0.0f,
        val2 = 0.0f,
        val3 = 0.0f,
        val4 = 0.0f,
        val5 = 0.0f,
        val6 = 0.0f,
        val7 = 0.0f,
        active_drag = drag_none(),
        active_group = GroupClassic(),
        sidebar = SidebarShown(),
        dock = DockRight(),
        settings = SettingsClosed(),
        bg_r = 0.07f,
        bg_g = 0.07f,
        bg_b = 0.07f,
        bg_h = 0.0f,
        bg_s = 0.0f,
        bg_v = 0.07f,
        set_page = 0,
        hex_edit = false,
        hex_dock = false,
        hex_len = 0,
        hex_val = 0,
        brush_sel = brush_sel_none(),
        saved_brush = sel_none(),
        sl_load = slider_loads_none(),
        brush_scroll = 0,
        panel_h = 0,
        active_swatch = swatch_sel_none(),
        pal = pal_new(),
        txt = text_new(UI_TEXT_CAP),
        vtxt = text_new(UI_VALUE_CAP),
        rejects = ui_rejects_none(),
        scale = 4,
        dock_seen = dock_key0(0.0f, 0),
        dock_pal = pal_new(),
        dock_tex = 0u
    }
    val () = ui_session_defaults(u)
in
    u
end

implement ui_state_free(u) = let
    val () = text_free(u.txt)
    val () = text_free(u.vtxt)
    val () = arrayptr_free(u.dock_pal)
in
    arrayptr_free(u.pal)
end

// --- Secim sinir donusumleri ---
// Dis dunya tamsayisi: ~1 = kayitli "secim yok" (selection_code'un yazdigi), [0, limit) = secim. Baska her deger
// reddedilir: @(false, _) doner, cagiran gorunur ret yazar (sessiz "secim yok"a dusurme yok).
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

// Kayitli renk ornegi secimi: ~1 = secim yok, [0, 12) = secim, baska her deger ret (@(false, _)).
implement swatch_selection_of_code(code) = let
    val k = airlock_int(code)
in
    if k = ~1 then
        @(true, swatch_sel_none())
    else if k < 0 then
        @(false, swatch_sel_none())
    else if k < 12 then
        @(true, swatch_sel_at(k))
    else
        @(false, swatch_sel_none())
end

implement selection_code(s) = if s.found then s.at else ~1

implement selection_is_at(s, i) = s.found && (s.at = i)

implement hsv_rgb(c) = let
    val @(r, g, b) = hsv_to_rgb(c.h, c.s, c.v)
in
    @{r = r, g = g, b = b}
end

implement rgb_hsv(c) = let
    val @(h, s, v) = rgb_to_hsv(c.r, c.g, c.b)
in
    @{h = (if g0float_gte(h, 1.0f) then 0.0f else h), s = s, v = v}
end

// Bayt basina en yakin tamsayi: x * 255 + 0.5 (negatif/NaN 0, 255 ustu 255).
fn byte_of(x: float):<> natLte(255) = float_trunc_sat(x * 255.0f + 0.5f, 255)

implement hex_of_rgb(c) = byte_of(c.r) * 65536 + byte_of(c.g) * 256 + byte_of(c.b)

fn unit_of_byte(b: natLte(255)):<> float = nzf_div(int2float_exact(b), posf_of_pos(255))

implement rgb_of_hex(v) = @{r = unit_of_byte(v / 65536), g = unit_of_byte((v / 256) mod 256), b = unit_of_byte(v mod 256)}
