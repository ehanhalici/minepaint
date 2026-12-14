// src/ui/ui.sats
// ui modulunun acik yuzu: arayuz durumunun kurulumu ve kenar cubugu widget'larinin olay/cizim girisleri (window modulu surer).
// Olay girislerinin donusu 0/1 bayragidir (1 = olay kenar cubugunda tuketildi / surukleme suruyor); aralik tiptedir.
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "gl/gl_io.sats"
staload "effect/need.sats"
staload "ui/widget_drag.sats"
staload "brushes/brush_group.sats"
staload "sys/buf.sats"
staload "sys/screen_px.sats"

// --- Arayuz durumu (G25: surec omurlu global yok) ---
// Secim: "yok" degeri -1 yerine tipte tasinir. Kalici durumda saklandigi icin DUZ kayittir (G08: yuklu
// kurucu her kurulumda GC'siz kutu ayirir). found = false iken at = 0'dir (tipte) ve okunmaz.
typedef Selection = [b:bool][k:nat | b || k == 0] @{
    found = bool(b),
    at = int(k)
}

// Renk ornegi secimi: indeks tipte [0, 12) araligindadir; palet erisimi (palette.dats) ret yolu olmadan yapilir.
typedef SwatchSel = [b:bool][k:nat | k < 12; b || k == 0] @{
    found = bool(b),
    at = int(k)
}

// Firca listesi: gruptaki firca sayisi ve kaydirma konumu tipte [0, BRUSH_LIST_MAX] araligindadir (liste satiri
// = kaydirma + gorunen satir toplami tasmasiz kanitlanir; sys/bounded_int.hats). Katalog gruplari en cok onlarca
// fircadir; tavan yalniz tamsayi araligidir.
#define BRUSH_LIST_MAX 65535
typedef ScrollPos = [s:nat | s <= BRUSH_LIST_MAX] int(s)

// Sahne metin tamponlari (UiState'te bir kez ayrilir, kare basina tahsis yok): etiket/firca adi kopyasi ve
// kaydirici deger metni ("%.2f", eski 16 baytlik kapasiteyle ayni kesme).
#define UI_TEXT_CAP 64
#define UI_VALUE_CAP 16

// Arayuz retleri VERI olarak doner (ui LOG_IO tutmaz; loglayan kabuktur). Son okumadan beri:
//   panel_size: widgets_render'a verilen panel yuksekligi [0, SCREEN_PX_MAX] disinda; kenar cubugu o karede
//               cizilmedi. {"level":"warn","event":"sidebar_panel","status":"rejected","reason":"out_of_range",
//               "fallback":"skip_frame"}
//   wheel_input: widgets_on_wheel'e verilen tekerlek adimi [-1, 1] disinda; liste kaydirilmadi (firca sayisi
//               katalogda tipte <= BRUSH_GROUP_MAX, ayristirilmaz). {"level":"warn","event":"sidebar_wheel",
//               "status":"rejected","reason":"out_of_range","fallback":"no_scroll"}
//   text_clip : UI_TEXT_CAP - 1 bayttan uzun bir etiket/ad kesilerek cizildi. {"level":"warn","event":"sidebar_text",
//               "status":"rejected","reason":"text_too_long","fallback":"truncate"}
typedef UiRejects = @{
    panel_size = bool,
    wheel_input = bool,
    text_clip = bool
}

// Kenar çubuğu görünürlüğü
datatype SidebarMode =
      SidebarShown
    | SidebarHidden

// Dock yani ve ayarlar penceresi: nullary kuruculu duz durum (G08: yuklu kurucu yok).
datatype DockSide =
      DockRight
    | DockLeft

// Dock genisligi sinirlari: en az DOCK_W_MIN piksel, en cok pencere genisliginin yarisi (widgets_dock_fit).
#define DOCK_W_MIN 250
// Ayarlar penceresi: secili kategori (0 dock, 1 arkaplan), hex alani duzenleme durumu (yazilan basamak sayisi ve degeri).
typedef SetPage = [p:nat | p <= 1] int(p)
typedef HexLen = [n:nat | n <= 6] int(n)
typedef HexVal = [v:nat | v <= 16777215] int(v)

datatype SettingsMode =
      SettingsClosed
    | SettingsOpen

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
    dock = DockSide,
    settings = SettingsMode,
    bg_r = float,
    bg_g = float,
    bg_b = float,
    bg_h = float,
    bg_s = float,
    bg_v = float,
    dock_w = ScreenExtent,
    set_page = SetPage,
    hex_edit = bool,
    // true: duzenlenen alan docktaki ana renk alani (false: ayarlar penceresinin arkaplan alani)
    hex_dock = bool,
    hex_len = HexLen,
    hex_val = HexVal,
    active_brush = Selection,
    brush_scroll = ScrollPos,
    panel_h = ScreenExtent,
    active_swatch = SwatchSel,
    pal = arrayptr(float, 36),
    txt = Text(UI_TEXT_CAP),
    vtxt = Text(UI_VALUE_CAP),
    rejects = UiRejects
}

fun ui_state_new():<!wrt> UiState = "ext#ui_state_new"
fun ui_state_free(u: UiState):<!wrt> void = "ext#ui_state_free"
// Raporlanmamis arayuz retleri (UiRejects): okunur ve temizlenir (her ret bir kez raporlanir).
fun widgets_take_rejects(u: &UiState):<!wrt> UiRejects = "ext#widgets_take_rejects"

fun widgets_render(
    gio: !GL_IO | sx: float,
    sy: float,
    sw: float,
    sh: int,
    u: &UiState
):<!exn,!ref,!wrt> void = "ext#widgets_render"
// Fare basma/hareket: uygulama yuzu (void; yonlendirme kabukta zaten yapildi, "tuketildi" bilgisi gerekmez) ve test
// yuzu (*_consumed: ayni etki, ek olarak 1 = olay bir arayuz ogesine dustu / surukleme suruyordu; tests/ui ui_trace).
// Tuketilme bilgisi etkiden bagimsiz saf bir yuklemdir (tiklama turu / surukleme turu), iki yuz ayni etkiyi yapar.
fun widgets_on_mouse_down{n,nb:int}(
    mx: LocalPx,
    my: ScreenPos,
    btn: int,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#widgets_on_mouse_down"
fun widgets_on_mouse_down_consumed{n,nb:int}(
    mx: LocalPx,
    my: ScreenPos,
    btn: int,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_down_consumed"
fun widgets_on_mouse_move{n,nb:int}(
    mx: LocalPx,
    my: ScreenPos,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#widgets_on_mouse_move"
fun widgets_on_mouse_move_consumed{n,nb:int}(
    mx: LocalPx,
    my: ScreenPos,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_move_consumed"
fun widgets_on_mouse_up{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#widgets_on_mouse_up"
fun widgets_is_dragging(u: &UiState):<> [b:nat | b <= 1] int(b) = "ext#widgets_is_dragging"
fun widgets_on_wheel(
    mx: LocalPx,
    my: ScreenPos,
    dy: int,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_on_wheel"
fun widgets_sidebar_shown(u: &UiState):<> bool = "ext#widgets_sidebar_shown"
fun widgets_dock_left(u: &UiState):<> bool = "ext#widgets_dock_left"
fun widgets_dock_w(u: &UiState):<> ScreenExtent = "ext#widgets_dock_w"
// Dock kenarindan surukleme: kenar bolgesine basma baslatir (1 = basildi); surukleme konumu genisligi
// [DOCK_W_MIN, win_w / 2] araligina oturtur. win_w degisince widgets_dock_fit genisligi yeniden oturtur.
fun widgets_try_dock_edge(
    mx: ScreenPos,
    win_w: ScreenExtent,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_try_dock_edge"
fun widgets_dock_drag(mx: ScreenPos, win_w: ScreenExtent, u: &UiState):<!wrt> void = "ext#widgets_dock_drag"
fun widgets_dock_fit(win_w: ScreenExtent, u: &UiState):<!wrt> void = "ext#widgets_dock_fit"
// Ayarlar penceresi klavye (yalniz hex alani duzenlenirken etkili): ch = ASCII (0-9, a-f, 8 geri, 13 enter, 27 birak).
fun widgets_settings_key(ch: int, u: &UiState):<!wrt> void = "ext#widgets_settings_key"
// Hex alani (ayarlar ya da dock) duzenleniyor mu.
fun widgets_hex_editing(u: &UiState):<> bool = "ext#widgets_hex_editing"
// Docktaki ana renk alani duzenleniyor mu (klavye olaylari ona gider).
fun widgets_dock_hex_editing(u: &UiState):<> bool = "ext#widgets_dock_hex_editing"
// Duzenlenen ana renk alanina karakter (widgets_settings_key ile ayni kodlar); Enter rengi uygular (firca rengi, ton
// cubugu ve SV imleci tam o renge gelir).
fun widgets_dock_hex_key{n,nb:int}(
    ch: int,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#widgets_dock_hex_key"
// Duzenlemeyi birakir (baska yere tiklama).
fun widgets_hex_cancel(u: &UiState):<!wrt> void = "ext#widgets_hex_cancel"
fun widgets_settings_open(u: &UiState):<> bool = "ext#widgets_settings_open"
// Kanvas arkaplan rengi (ayarlar penceresinden secilir; varsayilan 0.07 gri).
typedef BgColor = @{r = float, g = float, b = float}
fun widgets_bg_color(u: &UiState):<> BgColor = "ext#widgets_bg_color"
// Ayarlar penceresi (modal, pencere ortasinda): pencere koordinatinda basma / surukleme / kapatma. Donus 1 = olay
// pencerede tuketildi. win_w/win_h burada BIR kez ScreenExtent'e ayristirilir.
fun widgets_settings_press(
    mx: ScreenPos,
    my: ScreenPos,
    win_w: int,
    win_h: int,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_settings_press"
fun widgets_settings_drag(
    mx: ScreenPos,
    my: ScreenPos,
    win_w: int,
    win_h: int,
    u: &UiState
):<!wrt> void = "ext#widgets_settings_drag"
fun widgets_settings_close(u: &UiState):<!wrt> void = "ext#widgets_settings_close"
// Dis ayar dugmesi (disli): gx dugmenin sol kenari (dock'un kanvasa bakan kenarinin hemen yani).
fun widgets_try_click_gear(
    mx: ScreenPos,
    my: ScreenPos,
    gx: ScreenPos,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_try_click_gear"
fun widgets_render_gear(gio: !GL_IO | gx: float, u: &UiState):<!exn,!ref,!wrt> void = "ext#widgets_render_gear"
fun widgets_render_settings(
    gio: !GL_IO | win_w: int,
    win_h: int,
    u: &UiState
):<!exn,!ref,!wrt> void = "ext#widgets_render_settings"
fun widgets_on_edge_hover(
    mx: ScreenPos,
    my: ScreenPos,
    win_w: ScreenExtent,
    cur_time: double,
    u: &UiState
):<!wrt> void = "ext#widgets_on_edge_hover"
fun widgets_try_click_floating_toggle(
    mx: ScreenPos,
    my: ScreenPos,
    win_w: ScreenExtent,
    cur_time: double,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_try_click_floating_toggle"
fun widgets_render_floating_toggle(
    gio: !GL_IO | win_w: float,
    cur_time: double,
    u: &UiState
):<!exn,!ref,!wrt> void = "ext#widgets_render_floating_toggle"

// Oturum (G22): ui dosyaya ve gunluge dokunmaz; kabuk (window/effects.dats) satirlari cagiranin sabit tamponuna okur
// ve ui/session.sats session_load_line'a verir, okumanin bitisini burada tipli duz yanitla bildirir.
// Yukleme sonucu: cikistaki kaydetme politikasi ve kabugun loglayacagi retler (sira: no_path | satir retleri
// (line_rejects: ret tamponu dosya sirasiyla), too_many (too_many_lines), brush_not_in_group).
typedef LoadOutcome = @{
    policy = SavePolicy,
    no_path = bool,
    line_rejects = bool,
    too_many = bool,
    brush_not_in_group = bool
}

fun session_load_finish{n,nb:int}(
    r: Reply(nk_session_read, LoadReply),
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> LoadOutcome = "ext#session_load_finish"
// Kaydin sonucu (kabukta loglandi); cekirdek her alani kapsamli eslesmeyle karsilar.
fun session_save_done(r: Reply(nk_session_write, SaveReply)):<> void = "ext#session_save_done"
// Oturumun yazdigi alanlari (palet, renk, kaydiricilar, grup, firca, kaydirma, secili renk ornegi) ui_state_new'in
// baslangic degerlerine dondurur (tek kaynak: ui_state_new da bunu cagirir). Okuma hatasinda kismen uygulanmis
// satirlari geri alir.
fun ui_session_defaults(u: &UiState):<!wrt> void = "ext#ui_session_defaults"
