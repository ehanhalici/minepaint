// src/ui/layout.sats
// Kenar cubugu yerlesimi (SAF; ui modulu ici yuz, gerceklemesi layout.dats). Her widget'in dikdortgeni TEK bir
// islevden gelir: cizim sahnesi (scene.dats) islevi panelin gercek kokeni (ox = sx) ve genisligiyle, isabet testi
// ayni islevi panel yerel kokeni (0) ve sabit panel genisligiyle (PANEL_W = 250, window/events.dats sidebar_w)
// cagirir. Isabet bolgesi cizilen dikdortgenin kendisi ya da onun sabit bir genisletmesidir; boylece "cizilen
// dikdortgenin icindeki nokta o widget'a isabet eder" yapiyla dogrudur (tests/ui layout_test sinar).
// Sayisal ifadeler refactor oncesi cizim/isabet ifadeleriyle bit duzeyinde aynidir (tests/ui GL izi).
staload "brushes/brush_group.sats"
staload "ui/slider_id.sats"
staload "sys/screen_px.sats"
staload "ui/ui.sats"

// Kayan dikdortgen: sol ust kose + genislik/yukseklik (piksel).
typedef Rect = @{
    x = float,
    y = float,
    w = float,
    h = float
}

// --- Dikdortgenler (ox: panelin sol kenari, sw: panel genisligi, sh: panel yuksekligi) ---
fun current_color_rect(ox: float):<> Rect = "ext#ui_current_color_rect"
fun swatch_rect{i:nat | i < 12}(ox: float, i: int(i)):<> Rect = "ext#ui_swatch_rect"
// Daraltma dugmesi: `right` panelin sag kenari (cizimde sx + sw, isabette PANEL_W).
fun collapse_rect(right: float):<> Rect = "ext#ui_collapse_rect"
fun collapse_rect_l(ox: float):<> Rect = "ext#ui_collapse_rect_l"
fun header_rule_rect(ox: float, sw: float):<> Rect = "ext#ui_header_rule_rect"
fun hue_rect(ox: float, sw: float):<> Rect = "ext#ui_hue_rect"
fun sv_rect(ox: float, sw: float):<> Rect = "ext#ui_sv_rect"
fun sv_rule_rect(ox: float, sw: float):<> Rect = "ext#ui_sv_rule_rect"
// Kaydirici satiri i: etiket satirinin y'si, iz dikdortgeni ve deger metninin x'i.
fun slider_row_y{i:nat | i < 8}(i: int(i)):<> float = "ext#ui_slider_row_y"
fun slider_track_rect{i:nat | i < 8}(
    ox: float,
    sw: float,
    i: int(i)
):<> Rect = "ext#ui_slider_track_rect"
fun slider_value_x(ox: float, sw: float):<> float = "ext#ui_slider_value_x"
fun brush_panel_rect(ox: float, sw: float, sh: float):<> Rect = "ext#ui_brush_panel_rect"
fun reset_rect(ox: float, sw: float):<> Rect = "ext#ui_reset_rect"
fun tab_rect{t:nat | t < 8}(ox: float, sw: ScreenExtent, t: int(t)):<> Rect = "ext#ui_tab_rect"
fun hex_rect(ox: float):<> Rect = "ext#ui_hex_rect"
fun brush_tile_rect{c:nat | c < 16}{r:nat | r <= 3609}(ox: float, c: int(c), r: int(r)):<> Rect = "ext#ui_brush_tile_rect"
fun toggle_rect(win_w: float):<> Rect = "ext#ui_toggle_rect"
// Daire dilimi i'nin kose noktasi (20 dilim, 21 kose: i = 20 ilk koseyi kapatir).
fun circle_vertex{i:nat | i <= 20}(
    cx: float,
    cy: float,
    radius: float,
    i: int(i)
):<> @(float, float) = "ext#ui_circle_vertex"
// Panel yuksekligine sigan firca satiri sayisi; yer yoksa da en az 1 satir (yerlesim politikasi). Ust sinir
// panel yuksekliginin araligindan gelir (satir + kaydirma toplami tasmasiz).
#define LIST_VISIBLE_MAX 3609
fun list_visible(sh: ScreenExtent):<> [n:pos | n <= LIST_VISIBLE_MAX] int(n) = "ext#list_visible"
// Karo sutun sayisi dock genisligine baglidir: [1, 16] (250 piksel = 4 karo). Gorunen yuva sayisi = satir * sutun,
// LIST_VISIBLE_MAX'a doyurulur.
fun tile_cols(sw: ScreenExtent):<> [c:pos | c <= 16] int(c) = "ext#ui_tile_cols"
fun list_slots(sh: ScreenExtent, sw: ScreenExtent):<> [n:pos | n <= LIST_VISIBLE_MAX] int(n) = "ext#ui_list_slots"

// --- Isabet testleri (panel yerel tamsayi koordinati ScreenPos / LocalPx, sabit panel genisligi) ---
// Karar tamsayidir: yerlesim tamsayi dikdortgenlerden (layout.dats *_irect) gelir; cizim kayan dikdortgenleri ayni
// tamsayilardan turetilir (ox + i2f(alan)), yani "cizilen dikdortgenin icindeki nokta isabet eder" yapiyla dogrudur.
fun hit_collapse(mx: LocalPx, my: ScreenPos):<> bool = "ext#ui_hit_collapse"
fun hit_hue(mx: LocalPx, my: ScreenPos):<> bool = "ext#ui_hit_hue"
fun hit_sv(mx: LocalPx, my: ScreenPos):<> bool = "ext#ui_hit_sv"
fun hit_reset(mx: LocalPx, my: ScreenPos):<> bool = "ext#ui_hit_reset"
fun hit_reset_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent):<> bool = "ext#ui_hit_reset_w"
fun hit_swatch(
    mx: LocalPx,
    my: ScreenPos
):<> [b:bool][i:nat | i < 12; b || i == 0] @(bool(b), int(i)) = "ext#ui_hit_swatch"
fun hit_slider(mx: LocalPx, my: ScreenPos):<> @(bool, SliderId) = "ext#ui_hit_slider"
fun hit_tab(mx: LocalPx, my: ScreenPos):<> @(bool, BrushGroup) = "ext#ui_hit_tab"
fun hit_tab_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent):<> @(bool, BrushGroup) = "ext#ui_hit_tab_w"
fun hit_hex_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent):<> bool = "ext#ui_hit_hex_w"
// Firca listesi satiri: panel yuksekligi ph, kaydirma ve gruptaki firca sayisi n ile; bos satir isabet degil.
// Bulunan indeks tipte [0, n) araligindadir.
fun hit_brush_row{n:nat}(
    mx: LocalPx,
    my: ScreenPos,
    ph: ScreenExtent,
    scroll: ScrollPos,
    n: int(n)
):<> [b:bool][k:nat | k < n || k == 0; b || k == 0] @(bool(b), int(k)) = "ext#ui_hit_brush_row"
fun hit_brush_window(
    mx: LocalPx,
    my: ScreenPos,
    sh: ScreenExtent
):<> bool = "ext#ui_hit_brush_window"
fun hit_floating_toggle(
    mx: ScreenPos,
    my: ScreenPos,
    win_w: ScreenExtent
):<> bool = "ext#ui_hit_floating_toggle"
fun hit_edge_zone(
    mx: ScreenPos,
    my: ScreenPos,
    win_w: ScreenExtent
):<> bool = "ext#ui_hit_edge_zone"
// Dock genisligi sw'ye gore isabet testleri (yukaridakiler sw = 250 sabit genisligiyle ayni sonucu verir). left:
// sol dock'ta gizleme dugmesi dock'un sol ucundadir.
fun hit_collapse_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent, left: bool):<> bool = "ext#ui_hit_collapse_w"
fun hit_hue_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent):<> bool = "ext#ui_hit_hue_w"
fun hit_sv_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent):<> bool = "ext#ui_hit_sv_w"
fun hit_slider_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent):<> @(bool, SliderId) = "ext#ui_hit_slider_w"
fun hit_brush_row_w{n:nat}(
    mx: LocalPx,
    my: ScreenPos,
    sw: ScreenExtent,
    ph: ScreenExtent,
    scroll: ScrollPos,
    n: int(n)
):<> [b:bool][k:nat | k < n || k == 0; b || k == 0] @(bool(b), int(k)) = "ext#ui_hit_brush_row_w"
fun hit_brush_window_w(mx: LocalPx, my: ScreenPos, sw: ScreenExtent, sh: ScreenExtent):<> bool = "ext#ui_hit_brush_window_w"
fun track_ratio_w(mx: LocalPx, sw: ScreenExtent):<> float = "ext#ui_track_ratio_w"
fun track_frac_w(mx: LocalPx, sw: ScreenExtent):<> float = "ext#ui_track_frac_w"
// Ton cubugu / SV kutusu / kaydirici izinde yatay konum -> oran: track_ratio kirpmaz (kaydirici), track_frac [0, 1]'e
// oturtur (ton/SV: iz disinda uca oturur, surukleme); sv_value_at SV kutusunda dikey konum -> deger.
fun track_ratio(mx: LocalPx):<> float = "ext#ui_track_ratio"
fun track_frac(mx: LocalPx):<> float = "ext#ui_track_frac"
fun sv_value_at(my: ScreenPos):<> float = "ext#ui_sv_value_at"

// Kenar uzerinde gezinme sonrasi 1 saniyelik pencere: yuzen dugme gorunur ve tiklanabilir; son 0.3 sn solar.
fun toggle_window_open(dt: double):<> bool = "ext#ui_toggle_window_open"
fun toggle_alpha(dt: double):<> float = "ext#ui_toggle_alpha"

// Isabet testinin siniflandirma sonucu (yalniz testler ve teshis icin; kenar cubugu tiklamasi widgets.dats'ta
// dogrusal SidebarClick ile uygulanir). index: ornek/kaydirici/sekme/firca indeksi, digerlerinde 0.
datatype HitTarget =
    | HitNone
    | HitCollapse
    | HitSwatch
    | HitHue
    | HitSv
    | HitSlider
    | HitReset
    | HitTab
    | HitHex
    | HitBrush

fun sidebar_hit_probe{n:nat}(
    mx: LocalPx,
    my: ScreenPos,
    ph: ScreenExtent,
    scroll: ScrollPos,
    nbrush: int(n)
):<> @(HitTarget, [k:nat] int(k)) = "ext#ui_sidebar_hit_probe"

// ===================== Ayar dugmesi ve ayarlar penceresi =====================
// Dis ayar dugmesi (disli): dock'un kanvasa bakan kenarinin hemen yaninda; gx sol kenari. Cizim ve isabet ayni
// tamsayi dikdortgenden (layout.dats gear_irect) gelir.
fun gear_rect(gx: float):<> Rect = "ext#ui_gear_rect"
fun hit_gear(mx: ScreenPos, my: ScreenPos, gx: ScreenPos):<> bool = "ext#ui_hit_gear"
// Ayarlar penceresi (modal, pencere ortasinda): parcalari panel kokenine (ox, oy) gore yerlesir. Kok pencere
// boyutundan tamsayi bolmeyle gelir (pencere panelden kucukse 0); cizim kayan kokeni ayni tamsayidan turetir.
datatype SetPart =
    | SpPanel
    | SpClose
    | SpNav0
    | SpNav1
    | SpRule
    | SpDockL
    | SpDockR
    | SpHue
    | SpSv
    | SpPreview
    | SpHex

fun settings_origin(ext: ScreenExtent, size: natLte(600)):<> [k:nat | k <= SCREEN_PX_MAX] int(k) = "ext#ui_settings_origin"
fun set_rect(p: SetPart, ox: float, oy: float):<> Rect = "ext#ui_set_rect"

datatype SetHit =
    | SetHitNone
    | SetHitPanel
    | SetHitClose
    | SetHitNav0
    | SetHitNav1
    | SetHitDockL
    | SetHitDockR
    | SetHitHue
    | SetHitSv
    | SetHitHex

fun settings_hit(
    mx: ScreenPos,
    my: ScreenPos,
    win_w: ScreenExtent,
    win_h: ScreenExtent,
    page: SetPage
):<> SetHit = "ext#ui_settings_hit"
// Surukleme: imlec konumundan ton / doygunluk / deger orani ([0, 1]'e oturur).
fun set_hue_frac(mx: ScreenPos, win_w: ScreenExtent):<> float = "ext#ui_set_hue_frac"
fun set_sv_s(mx: ScreenPos, win_w: ScreenExtent):<> float = "ext#ui_set_sv_s"
fun set_sv_v(my: ScreenPos, win_h: ScreenExtent):<> float = "ext#ui_set_sv_v"
