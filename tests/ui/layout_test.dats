// tests/ui/layout_test.dats
// modul: ui
// GL'siz yerlesim testinin ATS tarafi (tests/ui/run.sh derler; denetimler tests/ui/layout_main.c'dedir).
// Saf sahnenin (ui/scene.dats) imleci burada GL'siz cekilir: her komut C kaydedicisine (lt_emit) yazilir. GL
// yorumlayicisi (ui/render.dats) ve kaydedici GL baglanmaz.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "sys/screen_px.sats"
staload "sys/buf.sats"
staload "ui/ui.sats"
staload "ui/state.sats"
staload "ui/sidebar_state.sats"
staload "ui/layout.sats"
staload "ui/text_art.sats"
staload "gfx/draw_cmd.sats"
staload "ui/scene.sats"

extern fun lt_emit(
    tag: int,
    prim: int,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    r: float,
    g: float,
    b: float,
    a: float
):<!exn,!ref,!wrt> void = "ext#lt_emit"

fn tag_code(t: CmdTag):<> int =
    case+ t of
    | CmdState2D() => 0
    | CmdFill() => 2
    | CmdFrame() => 3
    | CmdBegin() => 4
    | CmdColor3() => 5
    | CmdColor4() => 6
    | CmdVertex() => 7
    | CmdEnd() => 8
    | CmdVertexC() => 9
    | CmdTexOn() => 10
    | CmdVertexT() => 11

fn prim_code(p: Prim):<> int =
    case+ p of
    | PrimQuads() => 0
    | PrimQuadStrip() => 1
    | PrimTriangleFan() => 2
    | PrimTriangles() => 3
    | PrimTriangleStrip() => 4

// Cekme dongusu (render.dats scene_pump'in GL'siz esi): olcu m her komutta kesin azalir.
fun lt_pump{m:nat} .<m>. (c: SceneCur(m), d: &SceneData, u: &UiState):<!exn,!ref,!wrt> void =
    if scene_pending(c) then let
        val @(cmd, next) = scene_next(c, d, u)
        val () = lt_emit(
            tag_code(cmd.tag),
            prim_code(cmd.prim),
            cmd.x0,
            cmd.y0,
            cmd.x1,
            cmd.y1,
            cmd.r,
            cmd.g,
            cmd.b,
            cmd.a
        )
    in
        lt_pump(next, d, u)
    end else
        ()

// Sahne: varsayilan durum + secili ornek, grup, kaydirma ve firca secimi (kodlar selection_of_code ile). Panel
// yuksekligi ve kaydirma ui ile ayni ayristiricilardan gecer (gecersiz yukseklikte sahne cizilmez; gecersiz kaydirma
// 0 olur).
extern fun lt_scene(
    sx: float,
    sw: float,
    sh: int,
    swatch: int,
    group: int,
    scroll: int,
    brush: int
): void = "ext#lt_scene"

implement lt_scene(sx, sw, sh, swatch, group, scroll, brush) = let
    var u: UiState = ui_state_new()
    val @(ok_s, ssel) = swatch_selection_of_code(swatch)
    val () = if ok_s then u.active_swatch := ssel else ()
    val @(ok_g, g) = brush_group_try(group)
    val () = if ok_g then u.active_group := g else ()
    val @(ok_b, bsel) = brush_sel_of_code(u.active_group, brush)
    val () = u.brush_sel := bsel
    val @(ok_k, k) = ix_try(scroll, BRUSH_LIST_MAX + 1)
    val sc: ScrollPos = if ok_k then k else 0
    val () = u.brush_scroll := sc
    val () =
        if panel_layout_try(sh, u) then let
            var d: SceneData = scene_data_none()
            val c = scene_sidebar_begin(sx, 0.0f, sw, d, u)
        in
            lt_pump(c, d, u)
        end
in
    ui_state_free(u)
end

extern fun lt_toggle(win_w: float, now: double, hover: double): void = "ext#lt_toggle"

implement lt_toggle(win_w, now, hover) = let
    var u: UiState = ui_state_new()
    val () = u.sidebar := SidebarHidden()
    val () = u.edge_hover_time := hover
    var d: SceneData = scene_data_none()
    val c = scene_toggle_begin(win_w, now, d, u)
    val () = lt_pump(c, d, u)
in
    ui_state_free(u)
end

// Dinamik yazi sahnesi: tum kaydirici degerleri v, firca rengi rgb (0xRRGGBB); n >= 0 ise dock hex alani n basamak
// duzenleniyor (hex_val = rgb). Olcek q (ceyrek birim; aralik disi 4).
extern fun lt_value_scene(v: float, rgb: int, n: int, q: int): void = "ext#lt_value_scene"

implement lt_value_scene(v, rgb, n, q) = let
    var u: UiState = ui_state_new()
    val @(ok_q, qq) = ix_try(q - 4, 9)
    val () = if ok_q then u.scale := qq + 4 else ()
    val () = u.val0 := v
    val () = u.val1 := v
    val () = u.val2 := v
    val () = u.val3 := v
    val () = u.val4 := v
    val () = u.val5 := v
    val () = u.val6 := v
    val () = u.val7 := v
    val @(ok_c, c) = ix_try(rgb, 16777216)
    val () =
        if ok_c then let
            val () = u.cur_r := int2float_exact(c / 65536) / 255.0f
            val () = u.cur_g := int2float_exact((c / 256) mod 256) / 255.0f
        in
            u.cur_b := int2float_exact(c mod 256) / 255.0f
        end
    val @(ok_n, k) = ix_try(n, 7)
    val () =
        if ok_n * ok_c then let
            val () = u.hex_edit := true
            val () = u.hex_dock := true
            val () = u.hex_len := k
        in
            u.hex_val := c
        end
    val () =
        if panel_layout_try(768, u) then let
            var d: SceneData = scene_data_none()
            val c = scene_sidebar_begin(0.0f, 0.0f, 250.0f, d, u)
        in
            lt_pump(c, d, u)
        end
in
    ui_state_free(u)
end

// Tek etiket (kimlik i < TEXT_LABEL_N; disinda komut yok): sol kenar x, buyuk harf kutusunun ortasi ymid.
extern fun lt_label(i: int, x: float, ymid: float): void = "ext#lt_label"

implement lt_label(i, x, ymid) = let
    val @(ok, k) = ix_try(i, TEXT_LABEL_N)
in
    if ok then let
        var u: UiState = ui_state_new()
        var d: SceneData = scene_data_none()
        val c = scene_label_begin(x, ymid, label_at(k), 1.0f, 1.0f, 1.0f, d, u)
        val () = lt_pump(c, d, u)
    in
        ui_state_free(u)
    end
end

// Etiket tablosu: parca sayisi, j. parcanin blok uzunlugu / ucgen / kontur / kose sayisi, murekkep kutusu (1/16 px), buyuk harf
// yuksekligi (gecersiz indeks ~1).
extern fun lt_label_n(i: int): int = "ext#lt_label_n"

implement lt_label_n(i) = let
    val @(ok, k) = ix_try(i, TEXT_LABEL_N)
in
    if ok then label_n(label_at(k)) else ~1
end

extern fun lt_label_piece(i: int, j: int, what: int): int = "ext#lt_label_piece"

implement lt_label_piece(i, j, what) = let
    val @(ok, k) = ix_try(i, TEXT_LABEL_N)
in
    if ok then let
        val l = label_at(k)
        val @(okj, jj) = ix_try(j, label_n(l))
    in
        if okj then let
            val @(pc, _, _) = label_piece(l, jj)
        in
            if what = 0 then piece_len(pc) else if what = 1 then piece_ntri(pc) else if what = 2 then piece_ncontour(pc) else piece_nvtx(pc)
        end else
            ~1
    end else
        ~1
end

extern fun lt_label_box(i: int, what: int): int = "ext#lt_label_box"

implement lt_label_box(i, what) = let
    val @(ok, k) = ix_try(i, TEXT_LABEL_N)
in
    if ok then let
        val l = label_at(k)
        val @(x0, y0, x1, y1) = label_box(l)
        val v = (if what = 0 then x0 else if what = 1 then y0 else if what = 2 then x1 else if what = 3 then y1 else label_cap(l)): ArtCoord
    in
        v - ART_OFF
    end else
        ~1
end

// Bayt -> glif: ilerleme (1/16 px; glif yoksa ~1) ya da blok uzunlugu.
extern fun lt_glyph(b: int, what: int): int = "ext#lt_glyph"

implement lt_glyph(b, what) = let
    val @(ok, pc, adv) = glyph_of_byte(b)
in
    if not(ok) then ~1 else if what = 0 then adv - ART_OFF else piece_len(pc) * 1000 + piece_ntri(pc)
end

// Isabet: hedef * 1000 + indeks (gecersiz panel yuksekligi / kaydirma / sayi: ~1). Kod aritmetigi tasmasiz
// (bounded_int): hedef [0, 8], indeks [0, 1000000] disindaysa ~1.
fn target_code(t: HitTarget): [c:nat | c <= 9] int(c) =
    case+ t of
    | HitNone() => 0
    | HitCollapse() => 1
    | HitSwatch() => 2
    | HitHue() => 3
    | HitSv() => 4
    | HitSlider() => 5
    | HitReset() => 6
    | HitTab() => 7
    | HitBrush() => 8
    | HitHex() => 9

extern fun lt_probe(mx: int, my: int, ph: int, scroll: int, n: int): int = "ext#lt_probe"

implement lt_probe(mx, my, ph, scroll, n) = let
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val @(ok_h, h) = screen_extent_try(ph)
    val @(ok_s, sc) = ix_try(scroll, BRUSH_LIST_MAX + 1)
    val @(ok_n, c) = ix_try(n, BRUSH_LIST_MAX + 1)
in
    if ok_x * ok_y * ok_h * ok_s * ok_n then let
        val @(t, k) = sidebar_hit_probe(px, py, h, sc, c)
    in
        if k <= 1000000 then
            target_code(t) * 1000 + k
        else
            ~1
    end else
        ~1
end

extern fun lt_hit_toggle(mx: int, my: int, win_w: int): bool = "ext#lt_hit_toggle"

implement lt_hit_toggle(mx, my, win_w) = let
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val @(ok_w, w) = screen_extent_try(win_w)
in
    if ok_x * ok_y * ok_w then
        hit_floating_toggle(px, py, w)
    else
        false
end

extern fun lt_hit_edge(mx: int, my: int, win_w: int): bool = "ext#lt_hit_edge"

implement lt_hit_edge(mx, my, win_w) = let
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val @(ok_w, w) = screen_extent_try(win_w)
in
    if ok_x * ok_y * ok_w then
        hit_edge_zone(px, py, w)
    else
        false
end

extern fun lt_hit_window(mx: int, my: int, sh: int): bool = "ext#lt_hit_window"

implement lt_hit_window(mx, my, sh) = let
    val @(ok_x, px) = screen_pos_try(mx)
    val @(ok_y, py) = screen_pos_try(my)
    val @(ok_h, h) = screen_extent_try(sh)
in
    if ok_x * ok_y * ok_h then
        hit_brush_window_w(px, py, DOCK_W, h)
    else
        false
end

// Cizim dikdortgenleri (layout.sats; sahnenin kullandigi islevlerin aynisi).
extern fun lt_rect_collapse(right: float): Rect = "ext#lt_rect_collapse"

implement lt_rect_collapse(right) = collapse_rect(right)

extern fun lt_rect_swatch(ox: float, i: int): Rect = "ext#lt_rect_swatch"

implement lt_rect_swatch(ox, i) = let
    val @(ok, k) = ix_try(i, 12)
in
    if ok then
        swatch_rect(ox, k)
    else
        @{x = 0.0f, y = 0.0f, w = ~1.0f, h = ~1.0f}
end

extern fun lt_rect_hue(ox: float, sw: float): Rect = "ext#lt_rect_hue"

implement lt_rect_hue(ox, sw) = hue_rect(ox, sw)

extern fun lt_rect_sv(ox: float, sw: float): Rect = "ext#lt_rect_sv"

implement lt_rect_sv(ox, sw) = sv_rect(ox, sw)

extern fun lt_rect_track(ox: float, sw: float, i: int): Rect = "ext#lt_rect_track"

implement lt_rect_track(ox, sw, i) = let
    val @(ok, k) = ix_try(i, 8)
in
    if ok then
        slider_track_rect(ox, sw, k)
    else
        @{x = 0.0f, y = 0.0f, w = ~1.0f, h = ~1.0f}
end

extern fun lt_rect_reset(ox: float): Rect = "ext#lt_rect_reset"

implement lt_rect_reset(ox) = reset_rect(ox, 250.0f)

extern fun lt_rect_tab(ox: float, t: int): Rect = "ext#lt_rect_tab"

implement lt_rect_tab(ox, t) = let
    val @(ok, k) = ix_try(t, 8)
in
    if ok then
        tab_rect(ox, k)
    else
        @{x = 0.0f, y = 0.0f, w = ~1.0f, h = ~1.0f}
end

extern fun lt_rect_hex(ox: float): Rect = "ext#lt_rect_hex"

implement lt_rect_hex(ox) = hex_rect(ox)

extern fun lt_rect_row(ox: float, row: int): Rect = "ext#lt_rect_row"

implement lt_rect_row(ox, row) = let
    val @(ok, k) = ix_try(row, 3610)
in
    if ok then
        brush_tile_rect(ox, k)
    else
        @{x = 0.0f, y = 0.0f, w = ~1.0f, h = ~1.0f}
end

extern fun lt_rect_toggle(win_w: float): Rect = "ext#lt_rect_toggle"

implement lt_rect_toggle(win_w) = toggle_rect(win_w)

extern fun lt_rect_panel(ox: float, sw: float, sh: float): Rect = "ext#lt_rect_panel"

implement lt_rect_panel(ox, sw, sh) = brush_panel_rect(ox, sw, sh)

extern fun lt_list_visible(sh: int): int = "ext#lt_list_visible"

implement lt_list_visible(sh) = let
    val @(ok, h) = screen_extent_try(sh)
in
    if ok then list_visible(h) else ~1
end

extern fun lt_brush_count(g: int): int = "ext#lt_brush_count"

implement lt_brush_count(g) = let
    val @(ok, grp) = brush_group_try(g)
in
    if ok then brush_count(grp) else ~1
end

// --- Ayar dugmesi ve ayarlar penceresi ---
extern fun lt_settings_scene(win_w: int, win_h: int, left: int, page: int): void = "ext#lt_settings_scene"

implement lt_settings_scene(win_w, win_h, left, page) = let
    var u: UiState = ui_state_new()
    val () = if page >= 2 then u.scale := 8 else ()
    val () = if (page = 1) + (page = 3) then u.set_page := 1 else ()
    val () = if left > 0 then u.dock := DockLeft() else ()
    var d: SceneData = scene_data_none()
    val c = scene_settings_begin(win_w, win_h, d, u)
    val () = lt_pump(c, d, u)
in
    ui_state_free(u)
end

extern fun lt_gear_scene(gx: float): void = "ext#lt_gear_scene"

implement lt_gear_scene(gx) = let
    var u: UiState = ui_state_new()
    var d: SceneData = scene_data_none()
    val c = scene_gear_begin(gx, d, u)
    val () = lt_pump(c, d, u)
in
    ui_state_free(u)
end

// Dock kopyasi sahnesi (DockReuse): mantiksal dikdortgen [sx, lx1) x [0, ly1).
extern fun lt_dock_copy_scene(sx: float, lx1: float, ly1: float): void = "ext#lt_dock_copy_scene"

implement lt_dock_copy_scene(sx, lx1, ly1) = let
    var u: UiState = ui_state_new()
    var d: SceneData = scene_data_none()
    val g = @{
        log = @{sx = sx, sw = 250.0f, lx1 = lx1, ly1 = ly1, sh = 600},
        phys = @{px0 = 0, px1 = 250, pw = 250, ph = 600, win_w = 1000}
    }: DockGeom
    val c = scene_dock_copy_begin(g.log, d, u)
    val () = lt_pump(c, d, u)
in
    ui_state_free(u)
end

fn set_part_of(k: int):<> SetPart =
    case+ k of
    | 0 => SpPanel()
    | 1 => SpClose()
    | 2 => SpNav0()
    | 3 => SpNav1()
    | 4 => SpRule()
    | 5 => SpDockL()
    | 6 => SpDockR()
    | 7 => SpHue()
    | 8 => SpSv()
    | 9 => SpPreview()
    | _ => SpHex()

extern fun lt_set_rect(part: int, ox: float, oy: float): Rect = "ext#lt_set_rect"

implement lt_set_rect(part, ox, oy) = set_rect(set_part_of(part), ox, oy)

extern fun lt_set_origin(ext: int, size: int): int = "ext#lt_set_origin"

implement lt_set_origin(ext, size) = let
    val @(ok, e) = screen_extent_try(ext)
in
    if ok then (if size = 560 then settings_origin(e, 560) else settings_origin(e, 300)) else ~1
end

// Isabet kodu: 0 yok, 1 panel, 2 kapat, 3 nav0, 4 nav1, 5 sol, 6 sag, 7 ton, 8 sv, 9 hex (gecersiz boyut ~1).
extern fun lt_set_hit(mx: int, my: int, win_w: int, win_h: int, page: int): int = "ext#lt_set_hit"

implement lt_set_hit(mx, my, win_w, win_h, page) = let
    val @(ok_x, x) = screen_pos_try(mx)
    val @(ok_y, y) = screen_pos_try(my)
    val @(ok_w, w) = screen_extent_try(win_w)
    val @(ok_h, h) = screen_extent_try(win_h)
in
    if ok_x * ok_y * ok_w * ok_h then
        (
            case+ settings_hit(x, y, w, h, (if page > 0 then 1 else 0)) of
            | SetHitNone() => 0
            | SetHitPanel() => 1
            | SetHitClose() => 2
            | SetHitNav0() => 3
            | SetHitNav1() => 4
            | SetHitDockL() => 5
            | SetHitDockR() => 6
            | SetHitHue() => 7
            | SetHitSv() => 8
            | SetHitHex() => 9
        )
    else
        ~1
end

extern fun lt_gear_rect(gx: float): Rect = "ext#lt_gear_rect"

implement lt_gear_rect(gx) = gear_rect(gx)

extern fun lt_hit_gear(mx: int, my: int, gx: int): bool = "ext#lt_hit_gear"

implement lt_hit_gear(mx, my, gx) = let
    val @(ok_x, x) = screen_pos_try(mx)
    val @(ok_y, y) = screen_pos_try(my)
    val @(ok_g, g) = screen_pos_try(gx)
in
    if ok_x * ok_y * ok_g then hit_gear(x, y, g) else false
end

// --- Hex alani klavyesi (ayarlar penceresi; widgets_settings_key) ---
// Duzenleme bos alanla baslar (hex_begin ile ayni alanlar), keys karakter karakter verilir; sonuc which ile secilir:
// 0 = arkaplanin hex'i (hex_of_rgb), 1 = hex_len, 2 = hex_val, 3 = duzenleme suruyor mu (1/0).
fun lt_hex_feed{n:int}{i:nat | i <= n} .<n-i>. (s: string(n), n: size_t(n), i: size_t(i), u: &UiState): void =
    if i < n then (widgets_settings_key(char2int0(string_get_at(s, i)), u); lt_hex_feed(s, n, succ(i), u)) else ()

// C surucusu n = strlen(keys) verir.
extern fun lt_hex_keys{n:nat}(keys: string(n), n: size_t(n), which: int): int = "ext#lt_hex_keys"

implement lt_hex_keys(keys, n, which) = let
    var u: UiState = ui_state_new()
    val () = u.hex_edit := true
    val () = u.hex_dock := false
    val () = u.hex_len := 0
    val () = u.hex_val := 0
    val () = lt_hex_feed(keys, n, i2sz(0), u)
    val bg = widgets_bg_color(u)
    val r =
        if which = 0 then hex_of_rgb(bg)
        else if which = 1 then u.hex_len
        else if which = 2 then u.hex_val
        else (if u.hex_edit then 1 else 0)
    val () = ui_state_free(u)
in
    r
end

// --- HiDPI olcegi ayristiricisi (ui/ui_scale.dats ui_scale_parse) ---
// C surucusu n baytlik bir tampon verir (Text(n): son bayt tipte NUL; surucu tam dolu tamponda son bayta NUL olmayan
// bir bayt da yazabilir, ayristirici son bayti NUL sayar). Donus q * 10 + karar (0 kabul, 1 eksik, 2 aralik disi).
extern fun lt_scale_parse{n:int | 2 <= n; n <= 65536}(b: !Text(n), n: int(n)): int = "ext#lt_scale_parse"

implement lt_scale_parse(b, n) = let
    val r = ui_scale_parse(b, n)
    val v = (
        case+ r.verdict of
        | ScaleAccepted() => 0
        | ScaleMissing() => 1
        | ScaleOutOfRange() => 2
    ): int
in
    r.q * 10 + v
end

extern fun lt_dock_px{q:int}(q: int(q)): int = "ext#lt_dock_px"

implement lt_dock_px(q) =
    if (q >= 4) * (q <= 12) then ui_dock_px(q) else ~1

// --- F2: SV kutusu sahnesi (which 0: dock, renk h/s/v; 1: ayarlar penceresi arka plan sayfasi, 1000 x 600) ---
extern fun lt_sv_scene(h: float, s: float, v: float, which: int): void = "ext#lt_sv_scene"

implement lt_sv_scene(h, s, v, which) = let
    var u: UiState = ui_state_new()
    val c = hsv_rgb(@{h = h, s = s, v = v})
    val () =
        if which = 0 then let
            val () = u.cur_h := h
            val () = u.cur_s := s
            val () = u.cur_v := v
            val () = u.cur_r := c.r
            val () = u.cur_g := c.g
        in
            u.cur_b := c.b
        end else let
            val () = u.set_page := 1
            val () = u.bg_h := h
            val () = u.bg_s := s
            val () = u.bg_v := v
            val () = u.bg_r := c.r
            val () = u.bg_g := c.g
        in
            u.bg_b := c.b
        end
    var d: SceneData = scene_data_none()
    val () =
        if which = 0 then (
            if panel_layout_try(768, u) then lt_pump(scene_sidebar_begin(0.0f, 0.0f, 250.0f, d, u), d, u)
        ) else
            lt_pump(scene_settings_begin(1000, 600, d, u), d, u)
in
    ui_state_free(u)
end

// --- F3: gosterilen hex metni geri yazilabilir (tum 2^24 deger) ---
// C surucusu v'nin gosterilen metninin ("#%06X", scene.dats hex_print) i. basamagini verir; basamaklar ayarlar
// penceresinin hex alanina widgets_settings_key ile yazilir, Enter uygulanir ve arka planin hex'i v'ye esit olmali.
extern fun lt_hex_char(v: int, i: int): int = "ext#lt_hex_char"
extern fun lt_hex_roundtrip(): int = "ext#lt_hex_roundtrip"

implement lt_hex_roundtrip() = let
    var u: UiState = ui_state_new()
    fun feed{i:nat | i <= 6} .<6-i>. (v: int, i: int(i), u: &UiState): void =
        if i < 6 then (widgets_settings_key(lt_hex_char(v, i), u); feed(v, i + 1, u)) else ()
    fun loop{v:nat | v <= 16777216} .<16777216-v>. (v: int(v), bad: int, u: &UiState): int =
        if v < 16777216 then let
            val () = u.hex_edit := true
            val () = u.hex_dock := false
            val () = u.hex_len := 0
            val () = u.hex_val := 0
            val () = feed(v, 0, u)
            val () = widgets_settings_key(13, u)
            val ok = (hex_of_rgb(widgets_bg_color(u)) = v) && not(u.hex_edit)
        in
            loop(v + 1, (if ok then bad else bad + 1), u)
        end else
            bad
    val bad = loop(0, 0, u)
    val () = ui_state_free(u)
in
    bad
end

// --- HSV <-> RGB (ui/state.dats hsv_rgb, rgb_hsv): c = 0xRRGGBB; which 0: geri donen RGB'nin en buyuk kanal farki,
// 1: ton (F9: [0, 1)) ---
extern fun lt_hsv_rt(c: int, which: int): float = "ext#lt_hsv_rt"

implement lt_hsv_rt(c, which) = let
    val @(ok, k) = ix_try(c, 16777216)
    val x = rgb_of_hex(if ok then k else 0)
    val h = rgb_hsv(x)
    val y = hsv_rgb(h)
    fn absf(a: float):<> float = if a < 0.0f then ~a else a
    fn maxf(a: float, b: float):<> float = if a < b then b else a
in
    if which = 0 then maxf(absf(y.r - x.r), maxf(absf(y.g - x.g), absf(y.b - x.b))) else h.h
end
