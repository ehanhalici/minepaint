// src/ui/sidebar_state.sats
// Kenar cubugu durum islemleri (sekme, liste kaydirma, kaydiricilar, renk ornegi); ui icinde widgets.dats ve
// session.dats cagirir.
staload "canvas/canvas.sats"
staload "brushes/brush_group.sats"
staload "ui/slider_id.sats"
staload "ui/ui.sats"
staload "ui/layout.sats"
staload "sys/screen_px.sats"
staload "ui/text_art.sats"

// Sekme ve kaydirici etiketleri vektor resim kimligidir (ui/text_art.list), ekrana dize gitmez.
fun tab_label(g: BrushGroup):<> TextLabelAny = "ext#tab_label"
// Kaydirma konumu tipte dogaldir (ScrollPos); disaridan gelen deger (oturum dosyasi, tekerlek adimi) girisinde
// ayristirilir. Asagidaki iki toplam islev yalniz liste/panel boyutu degisimini yansitir ve sonucun araligi
// donus tipindedir (r + v <= c ya da r = 0; r <= s): kirpilan bir dis deger yoktur.
// Yerlesim: pencere boyutu ya da grup degisince konum en buyuk gecerli konumu asiyorsa ona iner.
fun scroll_fit{c:nat}{v:nat | v <= LIST_VISIBLE_MAX}{s:nat | s <= BRUSH_LIST_MAX + 1}(
    s: int(s),
    count: int(c),
    vis: int(v)
):<> [r:nat | r <= s; r + v <= c || r == 0] int(r) = "ext#scroll_fit"
// Tekerlek adimi: konum + adim [0, count - vis] araligina oturur (en ustte ~1, son sayfada 1 konumu degistirmez);
// eski `clamp(scroll + dy)` ile ayni sonuc, ama adim tipte [-1, 1] ve konum tipte dogal oldugundan kirpilan dis deger
// yoktur.
fun scroll_step
    {c:nat | c <= BRUSH_LIST_MAX}
    {v:pos | v <= LIST_VISIBLE_MAX}
    {s:nat | s <= BRUSH_LIST_MAX}
(
    s: int(s),
    dy: WheelStep,
    count: int(c),
    vis: int(v)
):<> [r:nat | r + v <= c || r == 0; r <= s + 1] int(r) = "ext#scroll_step"
// Cizimden once: panel yuksekligini kaydeder ve kaydirmayi yeni yukseklige gore oturtur (durum guncelleme; GL yok).
fun sync_panel_layout(sh: ScreenExtent, u: &UiState):<!wrt> void = "ext#sync_panel_layout"
// Kabuktan gelen panel yuksekligini (X pencere yuksekligi, int) BIR kez ScreenExtent'e ayristirir ve sync_panel_layout
// yapar: true. Aralik disi yukseklikte durum degismez, ret UiRejects.panel_size'a yazilir: false (o kare cizilmez).
fun panel_layout_try(sh: int, u: &UiState):<!wrt> bool = "ext#panel_layout_try"
fun slider_get_label(i: SliderId, u: &UiState):<> TextLabelAny = "ext#slider_get_label"
fun slider_get_val(i: SliderId, u: &UiState):<> float = "ext#slider_get_val"
fun slider_get_pct(i: SliderId, u: &UiState):<> float = "ext#slider_get_pct"
// Kaydiricinin gecerli araligi [alt, ust]; NaN dahil aralik disi deger false.
fun slider_accepts(i: SliderId, v: float, u: &UiState):<> bool = "ext#slider_accepts"
// Yalniz UI degerini yazar (firca ayari degismez); deger cagiranca slider_accepts ile dogrulanmis olmalidir.
fun slider_set_val(i: SliderId, v: float, u: &UiState):<!wrt> void = "ext#slider_set_val"
fun slider_update_from_pct{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    i: SliderId,
    pct: float,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#slider_update_from_pct"
fun sync_sliders{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#sync_sliders"
// Oturumdan kaydirici i'nin satiri okundu (F4; session.dats slider_of): yuklemede yalniz okunanlar fircaya yazilir.
fun slider_mark_loaded(i: SliderId, u: &UiState):<!wrt> void = "ext#slider_mark_loaded"
// Secili fircayi SECIMIN grubuyla uygular (secim yoksa etkisiz). Indeks yalniz kendi grubunun sayisiyla
// sinirlidir: baska bir grupla (ornegin gorunen sekme) uygulamak derlenmez (tests/negative/brush_sel_other_group.dats).
fun brush_sel_apply{n,nb:int}(canvas_ptr: CanvasIn(n), s: BrushSel, ca: !CanvasArena(n, nb)):<!wrt> void = "ext#brush_sel_apply"
fun commit_swatch(u: &UiState):<!wrt> void = "ext#commit_swatch"
// Gecerli firca rengi (RGB alanlari) ve canvas'in firca rengi birlikte yazilir.
fun set_current_rgb{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    c: Rgb,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#ui_set_current_rgb"
fun do_reset{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = "ext#do_reset"
