// src/ui/ui.sats
// ui modulunun acik yuzu: arayuz durumunun kurulumu ve kenar cubugu widget'larinin olay/cizim girisleri (window modulu surer).
// Olay girislerinin donusu 0/1 bayragidir (1 = olay kenar cubugunda tuketildi / surukleme suruyor); aralik tiptedir.
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "gfx/gfx.sats"
staload "gfx/draw_cmd.sats"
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

// --- Renk degerleri (etiketli duz kayitlar) ---
// Fonksiyonlar arasinda gecen renk RGB ya da HSV'dir; alan adlari tipin parcasidir: Hsv beklenen yere Rgb (ya da
// tersi) vermek derlenmez (tests/negative/hsv_as_rgb.dats). Bilesenler [0, 1] (sozlesme); Hsv.h [0, 1) (F9: 1.0 tonu
// 0 ile aynidir, donusum ui/state.sats rgb_hsv onu 0'a indirger). C'de tek alanli olmayan duz yapi, degerle gecer.
typedef Rgb = @{r = float, g = float, b = float}
typedef Hsv = @{h = float, s = float, v = float}

// --- Arayuz piksel cerceveleri (T6, F6/S8/S9) ---
// Pencere olaylarinin konumlari FIZIKSEL pikseldir; arayuz (bu modul) yalniz MANTIKSAL piksel (fiziksel * 4 / q, ScaleQ q)
// alir. Mantiksal degerler etiketli tek alanli kayittir: fiziksel bir tamsayi (ScreenPos/LocalPx/ScreenExtent) arayuz
// girisine verilemez (etiket/tip uyusmazligi; tests/negative/ui_phys_pos_to_hit.dats). Ureticileri yalniz kabugun
// olcek donusturuculeridir (window/step_pure.dats ui_pos, ui_extent, sidebar_local_x, gear_local_x; scale_log_* ve
// scale_cover_extent). C'de tek alanli duz yapi, degerle gecer (maliyetsiz).
typedef LogLocal = @{lloc = LocalPx}        // dock'un sol kenarina gore mantiksal x
typedef LogPos = @{lpos = ScreenPos}        // mantiksal pencere konumu (y; ayarlar penceresi / yuzen dugme icin x)
typedef LogExtent = @{lext = ScreenExtent}  // mantiksal pencere boyutu (fiziksel boyutu ORTEN tavan: F6)

// Secili firca GRUBUYLA birlikte (F1): indeks grubun firca sayisi n'nin altindadir (bulunduysa k < n). Firca yalniz
// `sel.grp` ile uygulanir (cv_apply_catalog_brush(c, sel.grp, sel.at, ca)); baska bir grupla (ornegin gorunen sekme
// u.active_group) uygulamak derlenmez: indeksin siniri o grubun sayisini kanitlamaz (tests/negative/
// brush_sel_other_group.dats). Karo vurgusu yalniz sel.grp gorunen sekmeyse gosterilir (state.sats brush_sel_shows).
// found = false iken at = 0 ve grp okunmaz (GroupClassic yazilir).
typedef BrushSel = [n:nat | n <= 36][b:bool][k:nat | k < n || (~b && k == 0)] @{
    grp = BrushGroupN(n),
    found = bool(b),
    at = int(k)
}

// Oturum dosyasindan okunan kaydirici satirlari (F4): bit k = kaydirici k (slider_id_to_int) satiri okundu. Yuklemede
// yalniz okunan kaydiricilar fircaya yazilir, okunmayanlar fircanin (katalog / baslangic) degerini sync_sliders ile
// alir (UI varsayilani fircayi ezmez). Tek bayt: UiState yigin kopyalarinda yer tutar (T008 yigin siniri); bitler
// yalniz sidebar_state.dats slider_mark_loaded / push_loaded_sliders'ta (sys/narrow.sats byte_or_bit, byte_has_bit).
typedef SliderLoads = uchar

// Firca listesi: kaydirma konumu SATIR sayisidir (F7; satir basina tile_cols() = 4 karo): ilk gorunen firca
// 4 * kaydirma (ui/layout.sats scroll_first), bu yuzden kaydirma her fircayi kendi sutununda tutar. Tipte
// [0, BRUSH_LIST_MAX] (liste indeksi = 4 * kaydirma + yuva toplami tasmasiz kanitlanir; sys/bounded_int.hats).
// Katalog gruplari en cok onlarca fircadir; tavan yalniz tamsayi araligidir. Oturum dosyasinda `scroll` ilk gorunen
// fircanin indeksidir (4 * satir; eski dosyadaki deger okunurken 4'e bolunur).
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

// Dock genisligi SABIT (mantiksal piksel): yeniden boyutlama yok. 4 karo sutunu tam sigar: 28 + 4 * 54 = 244 <= 250 < 298
// (tile_cols sonuc tipi, ui/layout.sats, bu esitsizligi cozucuye kanitlatir).
#define DOCK_W 250

// --- HiDPI olcegi (ScaleQ: ceyrek birim, sys/screen_px.sats) ---
// Acilista bir kez, pencereden once (S9): kabuk (win_x11/x11_window.dats read_ui_scale) Xlib'in kaynak
// dizgesini (XResourceManagerString) en cok XRM_CAP bayt bir Text(XRM_CAP) tamponuna kopyalar ve ui_scale_parse'a verir;
// en kucuk pencere boyutu ipucu bu olcekle eslemeden once yazilir. Sonuc (window/events.dats load_ui_scale) UiState.scale'e
// yazilir; ret (ScaleMissing / ScaleOutOfRange) q = 4 ile doner ve kabuk tek satir loglar
// (window/events.dats load_ui_scale; metin window/step_pure.dats ui_scale_reject_line). Yerlesim mantiksal pikseldedir (DOCK_W
// ve ui/layout sabitleri degismez); olcek yalniz sinirda uygulanir (cizim glScalef, girdi ve pencere yerlesimi
// window/step_pure.dats).
#define XRM_CAP 4096
// Karar, indeksli: 0 kabul, 1 eksik, 2 aralik disi (ret = indeks > 0; kabuk ret satirini yalniz k > 0'da ister).
datatype ScaleVerdict(int) =
    | ScaleAccepted(0)
    | ScaleMissing(1)
    | ScaleOutOfRange(2)

// Kabulde q = round(dpi / 24) (= dpi * 4 / 96, yarim yukari), retlerde q = 4.
typedef ScaleRead = @{q = ScaleQ, verdict = [k:int | 0 <= k; k <= 2] ScaleVerdict(k)}

// Ayristirici (saf; sscanf yok): dizgede (satirlar '\n' ile ayrilir) `Xft.dpi:` ile BASLAYAN ilk satir karar verir.
// Satir bicimi: `Xft.dpi:` [bosluk/sekme]* rakam+ ['.' rakam+] [bosluk/sekme]* ve satir sonu ('\n') ya da dizge sonu.
// Dizge sonu yalniz tampon dolu DEGILSE (NUL son bayttan once) kabul edilir: dolu tamponda son satir kesilmis olabilir.
// Tamsayi kismi d ile q = (d + 12) / 24 (yuvarlama sinirlari dpi = 24 k + 12 tamsayi oldugundan kesirli kisim q'yu
// degistirmez; dogrulanir, kullanilmaz). d 4 <= q <= 12 (84 <= d <= 299) ise ScaleAccepted, degilse ScaleOutOfRange
// (kirpma yok). Satir yok, bicim bozuk ya da tampon kesik -> ScaleMissing.
fun ui_scale_parse{n:int | 2 <= n; n <= 65536}(b: !Text(n), n: int(n)):<> ScaleRead = "ext#ui_scale_parse"
// Kaynak dizgesi okunamadi (kabuk; kopya beklenmeyen donus): ScaleMissing, q = 4.
fun ui_scale_missing():<> ScaleRead = "ext#ui_scale_missing"
// Dock'un fiziksel genisligi: DOCK_W * q / 4 (q = 4'te DOCK_W).
fun ui_dock_px(q: ScaleQ):<> [w:int | DOCK_W <= w; w <= 3 * DOCK_W] int(w) = "ext#ui_dock_px"
// Pencerenin en kucuk genisligi (S9, boyut ipucu): olcekli dock + 200 piksel tuval (q = 4'te 450, q = 8'de 700).
fun ui_min_window_w(q: ScaleQ):<> [w:int | DOCK_W + 200 <= w; w <= 3 * DOCK_W + 200] int(w) = "ext#ui_min_window_w"
// Ayarlar penceresi: secili kategori (0 dock, 1 arkaplan), hex alani duzenleme durumu (yazilan basamak sayisi ve degeri).
typedef SetPage = [p:nat | p <= 1] int(p)
typedef HexLen = [n:nat | n <= 6] int(n)
typedef HexVal = [v:nat | v <= 16777215] int(v)

datatype SettingsMode =
      SettingsClosed
    | SettingsOpen

// --- Dock onbellegi (kare basina tek dortgen kopya) ---
// Kenar cubugu sahnesi yalniz gorunur girdisi degisince yeniden cizilir; arada dock'un fiziksel dikdortgeni bir dokudan
// tek dokulu dortgenle pencereye kopyalanir (ui/render.dats widgets_render_dock; sahne ui/scene.sats
// scene_dock_copy_begin). Karar SAFTIR (widgets_dock_plan): kabugun kare
// plani (window/step_pure.dats app_frame_plan) DockGeom'u kurar ve karari plana yazar; GL kabugu yalniz uygular.
//   DockDirect : onbellek yok (dikdortgen pencereye sigmiyor, doku siniri asildi ya da pencere boyutu bu karede degisti): her kare cizilir (eski yol).
//   DockCreate : ilk kopya (doku adi henuz yok): doku uretilir, sonra DockRebuild gibi.
//   DockRebuild: sahne cizilir, dikdortgen dokuya kopyalanir, anahtar (DockKey + palet kopyasi) kaydedilir.
//   DockReuse  : anahtar ve palet kaydedilenle ayni: dokudan pencereye tek dortgen (GL_NEAREST, texel = piksel).
// Sahne komut akisi degismez (tests/ui izi widgets_render'dan alinir); onbellek yalniz kabuk yoludur.
//
// Cizim yuzeyinin yasi: pencere tamponunun boyunu OpenGL'de surucu belirler ve yeni boya ancak bir sonraki sunmada gecer. Boyutu
// degistiren olayin gorundugu karede (SURFACE_RESIZED) tampon hala eski boydadir: oradan alinan kopyanin eksik satirlari bos
// kalir ve kopya yeniden kullanildigi surece ekranda durur. O karede yalniz DockDirect kurulabilir (tipte); kopya, yeni boyda
// bir kare sunulduktan sonra alinir (window/step_pure.sats app_presented).
#define SURFACE_RESIZED 0
#define SURFACE_SETTLED 1
datatype SurfaceAge(int) =
    | SurfaceResized(SURFACE_RESIZED)
    | SurfaceSettled(SURFACE_SETTLED)
typedef SurfaceAge = [a:int] SurfaceAge(a)
datatype DockCache(int) =
    | {a:int} DockDirect(a)
    | DockCreate(SURFACE_SETTLED)
    | DockRebuild(SURFACE_SETTLED)
    | DockReuse(SURFACE_SETTLED)

// Doku yuksekligi tavani (fiziksel piksel; llvmpipe ve yaygin suruculerde GL_MAX_TEXTURE_SIZE >= 8192).
#define DOCK_TEX_MAX 8192

// Dock'un yerlesimi, iki cercevede ayri kayitlarda (T6): `log` MANTIKSAL (sx kenar cubugunun sol kenari, sw genisligi
// DOCK_W, sh yuksekligi: widgets_render argumanlari; dock dikdortgeninin sag ve alt kenari lx1 = px1 * 4 / q,
// ly1 = ph * 4 / q), `phys` FIZIKSEL (dikdortgen [px0, px1) x [0, ph), px1 - px0 = pw; pencere genisligi win_w; GL
// doku/kopya boyutlari). Bir cercevenin alani digerinin yerine yazilamaz (alan yolu g.log.* / g.phys.*).
typedef DockLog = @{sx = float, sw = float, lx1 = float, ly1 = float, sh = ScreenExtent}
typedef DockGeom = @{log = DockLog, phys = DockPhys}

typedef DockPlan(a:int) = @{cache = DockCache(a), g = DockGeom}
typedef DockPlan = [a:int] DockPlan(a)

// Kaydedilen anahtar: kenar cubugu sahnesinin okudugu TUM durum (yerlesim + UiState alanlari; palet ayri kopyada,
// UiState.dock_pal). Sahne bunlar disinda durum okumaz (txt/vtxt sahnenin kendi tamponlari, rejects yalniz yazilir).
typedef DockKey = @{
    sx = float,
    sh = int,
    px0 = int,
    pw = int,
    ph = int,
    left = bool,
    group = int,
    brush_found = bool,
    brush_at = int,
    scroll = int,
    panel_h = int,
    swatch_found = bool,
    swatch_at = int,
    // secili renk (r, g, b, h, s, v), kaydirici degerleri (val0..val7), tuval arka plani (r, g, b)
    cur = @(float, float, float, float, float, float),
    vals = @(float, float, float, float, float, float, float, float),
    bg = @(float, float, float),
    hex_edit = bool,
    hex_dock = bool,
    hex_len = int,
    hex_val = int,
    scale = int
}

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
    set_page = SetPage,
    hex_edit = bool,
    // true: duzenlenen alan docktaki ana renk alani (false: ayarlar penceresinin arkaplan alani)
    hex_dock = bool,
    hex_len = HexLen,
    hex_val = HexVal,
    // Secili firca (grubuyla; F1) ve oturumdan okunan ham firca kodu (yalniz yukleme sirasinda; session_load_finish
    // gruba karsi denetleyip brush_sel'e cevirir).
    brush_sel = BrushSel,
    saved_brush = Selection,
    // Oturumdan okunan kaydirici satirlari (F4; ui_session_defaults hepsini SlAbsent yapar).
    sl_load = SliderLoads,
    brush_scroll = ScrollPos,
    panel_h = ScreenExtent,
    active_swatch = SwatchSel,
    pal = arrayptr(float, 36),
    txt = Text(UI_TEXT_CAP),
    vtxt = Text(UI_VALUE_CAP),
    rejects = UiRejects,
    // HiDPI olcegi (acilista bir kez yazilir; varsayilan 4 = %100)
    scale = ScaleQ,
    // Dock onbellegi: son kopyanin anahtari ve palet kopyasi (acilista bir kez ayrilir); dock_ready: cizim ara
    // katmaninda gecerli bir kopya var (widgets_dock_mark yazar).
    dock_seen = DockKey,
    dock_pal = arrayptr(float, 36),
    dock_ready = bool
}

fun ui_state_new():<!wrt> UiState = "ext#ui_state_new"
fun ui_state_free(u: UiState):<!wrt> void = "ext#ui_state_free"
// Raporlanmamis arayuz retleri (UiRejects): okunur ve temizlenir (her ret bir kez raporlanir).
fun widgets_take_rejects(u: &UiState):<!wrt> UiRejects = "ext#widgets_take_rejects"

// Dock onbellegi karari (saf): DockReuse yalniz doku varken ve anahtar + palet kaydedilenle ayniyken.
fun widgets_dock_plan{a:int}(age: SurfaceAge(a), g: DockGeom, u: &UiState):<> DockPlan(a) = "ext#widgets_dock_plan"
// Eldeki kopya gecersiz (pencere boyutu degisti): sonraki plan DockCreate olur.
fun widgets_dock_drop(u: &UiState):<!wrt> void = "ext#widgets_dock_drop"
// Kopyadan (gfx_dock_capture) sonra anahtari ve paleti kaydeder, kopyayi gecerli isaretler (kabuk cagirir).
fun widgets_dock_mark(g: DockGeom, u: &UiState):<!wrt> void = "ext#widgets_dock_mark"
// Kenar cubugu, onbellek planiyla (ayar dugmesi ayri cizilir: widgets_render_gear).
fun widgets_render_dock(gio: !GFX_IO | p: DockPlan, u: &UiState, gfx: !Gfx):<!exn,!ref,!wrt> void = "ext#widgets_render_dock"
fun widgets_render(
    gio: !GFX_IO | sx: float,
    sy: float,
    sw: float,
    sh: int,
    u: &UiState,
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#widgets_render"
// Fare basma/hareket: uygulama yuzu (void; yonlendirme kabukta zaten yapildi, "tuketildi" bilgisi gerekmez) ve test
// yuzu (*_consumed: ayni etki, ek olarak 1 = olay bir arayuz ogesine dustu / surukleme suruyordu; tests/ui ui_trace).
// Tuketilme bilgisi etkiden bagimsiz saf bir yuklemdir (tiklama turu / surukleme turu), iki yuz ayni etkiyi yapar.
fun widgets_on_mouse_down{n,nb:int}(
    mx: LogLocal,
    my: LogPos,
    btn: int,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#widgets_on_mouse_down"
fun widgets_on_mouse_down_consumed{n,nb:int}(
    mx: LogLocal,
    my: LogPos,
    btn: int,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_down_consumed"
fun widgets_on_mouse_move{n,nb:int}(
    mx: LogLocal,
    my: LogPos,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#widgets_on_mouse_move"
fun widgets_on_mouse_move_consumed{n,nb:int}(
    mx: LogLocal,
    my: LogPos,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_on_mouse_move_consumed"
fun widgets_on_mouse_up(u: &UiState):<!wrt> void = "ext#widgets_on_mouse_up"
fun widgets_is_dragging(u: &UiState):<> [b:nat | b <= 1] int(b) = "ext#widgets_is_dragging"
fun widgets_on_wheel(
    mx: LogLocal,
    my: LogPos,
    dy: int,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_on_wheel"
fun widgets_sidebar_shown(u: &UiState):<> bool = "ext#widgets_sidebar_shown"
fun widgets_dock_left(u: &UiState):<> bool = "ext#widgets_dock_left"
// Dock'un FIZIKSEL genisligi (ui_dock_px(scale)): pencere yerlesimi (tuval genisligi ve sol kenari, kenar cubugu
// konumu; window/step_pure.dats) fiziksel pikseldedir. Dock'un icerigi mantiksal DOCK_W genisligindedir.
fun widgets_dock_w(u: &UiState):<> ScreenExtent = "ext#widgets_dock_w"
fun widgets_ui_scale(u: &UiState):<> ScaleQ = "ext#widgets_ui_scale"
fun widgets_set_ui_scale(u: &UiState, q: ScaleQ):<!wrt> void = "ext#widgets_set_ui_scale"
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
typedef BgColor = Rgb
fun widgets_bg_color(u: &UiState):<> BgColor = "ext#widgets_bg_color"
// Ayarlar penceresi (modal, pencere ortasinda): pencere koordinatinda basma / surukleme / kapatma; basma her zaman
// pencerede tuketilir. Konum ve pencere boyutu mantiksal.
fun widgets_settings_press(
    mx: LogPos,
    my: LogPos,
    win_w: LogExtent,
    win_h: LogExtent,
    u: &UiState
):<!wrt> void = "ext#widgets_settings_press"
fun widgets_settings_drag(
    mx: LogPos,
    my: LogPos,
    win_w: LogExtent,
    win_h: LogExtent,
    u: &UiState
):<!wrt> void = "ext#widgets_settings_drag"
fun widgets_settings_close(u: &UiState):<!wrt> void = "ext#widgets_settings_close"
// Dis ayar dugmesi (disli): gx dugmenin sol kenari; mx, my ve gx ayni koordinatta (kabuk dock'un sol kenarina gore
// mantiksal konum verir: window/step_pure.dats gear_local_x).
fun widgets_try_click_gear(
    mx: LogLocal,
    my: LogPos,
    gx: ScreenPos,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_try_click_gear"
fun widgets_render_gear(gio: !GFX_IO | gx: float, u: &UiState, gfx: !Gfx):<!exn,!ref,!wrt> void = "ext#widgets_render_gear"
fun widgets_render_settings(
    gio: !GFX_IO | win_w: int,
    win_h: int,
    u: &UiState,
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#widgets_render_settings"
fun widgets_on_edge_hover(
    mx: LogPos,
    my: LogPos,
    win_w: LogExtent,
    cur_time: double,
    u: &UiState
):<!wrt> void = "ext#widgets_on_edge_hover"
fun widgets_try_click_floating_toggle(
    mx: LogPos,
    my: LogPos,
    win_w: LogExtent,
    cur_time: double,
    u: &UiState
):<!wrt> [b:nat | b <= 1] int(b) = "ext#widgets_try_click_floating_toggle"
fun widgets_render_floating_toggle(
    gio: !GFX_IO | win_w: float,
    cur_time: double,
    u: &UiState,
    gfx: !Gfx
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
