// src/win_x11/x_io.sats
// X11 etkisi: sunucuya dokunan tum cagrilar X_IO kanitini odunc alir (kural R11: bu bildirimler yalniz burada).
// Kanit window.dats app_create'te (ekran acildiktan sonra) uretilir, app_destroy'da (ekran kapanmadan once) tuketilir.
// Olay yapilari (XEvent, XSetWindowAttributes, XSizeHints) win_x11/event.sats'ta `$extype_struct`'tir; alanlar ATS'te okunur.
staload "sys/capability.sats"
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"
staload "win_x11/gc_box.sats"
staload "sys/buf.sats"
staload "win_x11/event.sats"
staload "win_x11/raw_box.sats"
staload "win_x11/devlist.sats"
staload "sys/log_io.sats"
staload "sys/time_units.sats"
staload "window/input.sats"

stadef X_IO = WIN_IO(0)

// --- Sahipli C tutamaclari (assume YOK): kurucu baglama `[l:agez]` verir, prelude'un C NULL testi (atspre_ptr_isnot_null,
// `p != 0`) soyut tipte baglanir ve `bool(l > null)` kanitlar; yikici `{l:agz}` tuketir. NULL tutamac (l <= null) bir
// kaynak degildir: *_drop_null onu prelude'un C testiyle (atspre_ptr_is_null, `p == 0`; yan etkisiz satir ici islev)
// tuketir ve sonucu `bool(l <= null)` (tipte dogru) cagiranda dallanarak tuketilir. Hicbir C cagrisi bellek birakmaz.
fun XOpenDisplay(name: ptr(null)):<!exn,!ref,!wrt> [l:agez] DisplayAt(l) = "mac#XOpenDisplay"
fun display_isnot_null{l:addr}(d: !DisplayAt(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
fun display_drop_null{l:addr | l <= null}(
    d: DisplayAt(l)
):<> bool(l <= null) = "mac#atspre_ptr_is_null"
// XCloseDisplay 0 dondurur (libX11 ClDisplay.c): XlibRet ile tuketilir.
fun XCloseDisplay{l:agz}(pf: !X_IO | d: DisplayAt(l)):<!exn,!ref,!wrt> int = "mac#XCloseDisplay"
// Makro bicimleri (DefaultScreen, RootWindow) yerine Xlib'in islev bicimleri (libX11 Macros.c; B002 makroya baglamaz).
// Istemci tarafi okumadir (sunucuya gitmez): kanitsiz.
fun XDefaultScreen{ld:agz}(d: !DisplayAt(ld)):<> int = "mac#XDefaultScreen"
fun XRootWindow{ld:agz}(d: !DisplayAt(ld), screen: int):<> ulint = "mac#XRootWindow"
fun XDefaultRootWindow{ld:agz}(d: !DisplayAt(ld)):<> ulint = "mac#XDefaultRootWindow"
// Kaynak veritabani dizgesi (libX11 Xrm.c: Display'in xdefaults alani): XOpenDisplay aninda okunan RESOURCE_MANAGER kok
// ozelliginin NUL'lu kopyasi ya da NULL (ozellik yok). Bellek Display'e aittir (XCloseDisplay'e dek gecerli; cagiran
// birakmaz). Istemci tarafi okumadir (sunucuya gitmez): kanitsiz. Donus adres indeksli: NULL olmayani yalniz prelude
// `ptr_isnot_null` testinden sonra win_x11/xlib_copy.sats xcopy_cstr'e verilir.
fun XResourceManagerString{ld:agz}(d: !DisplayAt(ld)):<> [l:agez] ptr(l) = "mac#XResourceManagerString"

fun vis_isnot_null{l:addr}(v: !VisAt(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
fun vis_drop_null{l:addr | l <= null}(v: VisAt(l)):<> bool(l <= null) = "mac#atspre_ptr_is_null"
// Tutamacin adresi: prelude'un satir ici `(char *)p + ofs` islevi, ofs tipte 0: deger p'nin kendisidir (adres
// win_x11/xlib_copy.sats okumalarina kaynak olarak verilir; tutamac dogrusal kalir).
fun vis_addr{l:addr}(v: !VisAt(l), zero: size_t(0)):<> ptr(l) = "mac#atspre_add_ptr_bsz"
// XFree(XVisualInfo *) 1 dondurur (libX11 XFree.c): XlibRet ile tuketilir.
fun vis_free{l:agz}(pf: !X_IO | v: VisAt(l)):<!exn,!ref,!wrt> int = "mac#XFree"

// Sablona uyan gorseller (libX11 VisUtil.c): Display'in istemci tarafindaki gorsel tablosu taranir (sunucuya gitmez:
// kanitsiz); eslesme yoksa NULL.
fun XGetVisualInfo{ld:agz}(
    d: !DisplayAt(ld),
    vinfo_mask: lint,
    vinfo_template: &XVisualInfo,
    nitems: &int >> int
):<!exn,!ref,!wrt> [l:agez] VisAt(l) = "mac#XGetVisualInfo"

// Grafik baglami ve goruntu gonderimi (win_x11/image.dats). XInitImage istemci tarafidir: yalniz yapinin kendisine yazar.
fun XCreateGC{ld:agz}(
    pf: !X_IO | d: !DisplayAt(ld),
    drawable: ulint,
    valuemask: ulint,
    values: ptr(null)
):<!exn,!ref,!wrt> [l:agez] GcAt(l) = "mac#XCreateGC"
fun gc_isnot_null{l:addr}(gc: !GcAt(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
fun gc_drop_null{l:addr | l <= null}(gc: GcAt(l)):<> bool(l <= null) = "mac#atspre_ptr_is_null"
fun XFreeGC{ld:agz}{l:agz}(pf: !X_IO | d: !DisplayAt(ld), gc: GcAt(l)):<!exn,!ref,!wrt> int = "mac#XFreeGC"
fun XInitImage(im: &XImage):<!wrt> int = "mac#XInitImage"
fun XPutImage{ld:agz}{l:agz}(
    pf: !X_IO | d: !DisplayAt(ld),
    drawable: ulint,
    gc: !GcAt(l),
    im: &XImage,
    src_x: int,
    src_y: int,
    dest_x: int,
    dest_y: int,
    width: uint,
    height: uint
):<!exn,!ref,!wrt> int = "mac#XPutImage"

fun XCreateColormap{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    w: ulint,
    visual: ptr,
    alloc: int
):<!exn,!ref,!wrt> ulint = "mac#XCreateColormap"
fun XCreateWindow{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    parent: ulint,
    x: int,
    y: int,
    width: uint,
    height: uint,
    border_width: uint,
    depth: int,
    klass: uint,
    visual: ptr,
    valuemask: ulint,
    attributes: &XSetWindowAttributes
):<!exn,!ref,!wrt> ulint = "mac#XCreateWindow"

// Bilgi tasimayan Xlib donusleri (XStoreName, XFreeCursor, XFree ve XPeekEvent 1, XNextEvent 0 dondurur; libX11
// StName.c, FreeCurs.c, XFree.c, PeekEvent.c, NextEvent.c): gercek C donus tipiyle baglanir ve ATS'te dallanarak
// tuketilir (window.dats xlib_ret_*): beklenen deger -> devam, baska deger -> XlibRet tipli sonucu, kabuk tek satir loglar.
datatype XlibRet =
    | XlibRetExpected
    | XlibRetUnexpected

fun XStoreName{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    w: ulint,
    name: string
):<!exn,!ref,!wrt> int = "mac#XStoreName"
fun XInternAtom{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    name: string,
    only_if_exists: int
):<!exn,!ref,!wrt> ulint = "mac#"
fun XSetWMProtocols{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    w: ulint,
    atoms: ptr,
    n: int
):<!exn,!ref,!wrt> int = "mac#"
fun XSetWMNormalHints{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    w: ulint,
    hints: &XSizeHints
):<!exn,!ref,!wrt> void = "mac#"
fun XCreateFontCursor{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    shape: uint
):<!exn,!ref,!wrt> ulint = "mac#"
fun XFreeCursor{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    cursor: ulint
):<!exn,!ref,!wrt> int = "mac#XFreeCursor"
fun XPending{ld:agz}(pf: !X_IO | dpy: !DisplayAt(ld)):<!exn,!ref,!wrt> int = "mac#"
fun XNextEvent{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    ev: &XEvent? >> XEvent
):<!exn,!ref,!wrt> int = "mac#XNextEvent"
fun XPeekEvent{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    ev: &XEvent? >> XEvent
):<!exn,!ref,!wrt> int = "mac#XPeekEvent"
// Tus olayinin keysym'i (index 0): Xlib'in istemci tarafindaki klavye tablosundan okunur (kanitsiz, eski davranis).
fun XLookupKeysym(ev: &XKeyEvent, index: int):<!exn,!ref,!wrt> ulint = "mac#XLookupKeysym"
fun XEventsQueued{ld:agz}(pf: !X_IO | dpy: !DisplayAt(ld), mode: int):<!exn,!ref,!wrt> int = "mac#"
fun XFree(pf: !X_IO | p: ptr):<!exn,!ref,!wrt> int = "mac#XFree"
// XMapWindow, XDefineCursor, XDestroyWindow 1 dondurur (libX11 MapWindow.c, DefCursor.c, DestWind.c): XlibRet.
fun XMapWindow{ld:agz}(
    pf: !X_IO | d: !DisplayAt(ld),
    w: ulint
):<!exn,!ref,!wrt> int = "mac#XMapWindow"
fun XDefineCursor{ld:agz}(
    pf: !X_IO | d: !DisplayAt(ld),
    w: ulint,
    c: ulint
):<!exn,!ref,!wrt> int = "mac#XDefineCursor"
fun XDestroyWindow{ld:agz}(
    pf: !X_IO | d: !DisplayAt(ld),
    w: ulint
):<!exn,!ref,!wrt> int = "mac#XDestroyWindow"

// XI2 / Xlib sabitleri (nesne makrolari; deger baglamasi).
val XIAllDevices: int = "mac#XIAllDevices"
val XIMasterPointer: int = "mac#XIMasterPointer"
val XIMasterKeyboard: int = "mac#XIMasterKeyboard"
val XIValuatorClass: int = "mac#XIValuatorClass"
val XSuccess: int = "mac#Success"

// Cihaz listesi: XIQueryDevice `XIDeviceInfo *` (NULL = basarisiz) ve sayiyi *ndev'e yazar; liste sahipli tutamactir.
fun XIQueryDevice{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    deviceid: int,
    ndev: &int >> int
):<!exn,!ref,!wrt> [l:agez] DevListAt(l) = "mac#XIQueryDevice"
fun devlist_isnot_null{l:addr}(d: !DevListAt(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
fun devlist_drop_null{l:addr | l <= null}(
    d: DevListAt(l)
):<> bool(l <= null) = "mac#atspre_ptr_is_null"
fun devlist_addr{l:addr}(d: !DevListAt(l), zero: size_t(0)):<> ptr(l) = "mac#atspre_add_ptr_bsz"
// XIFreeDeviceInfo istemci tarafi serbest birakmadir (void; sunucuya gitmez).
fun XIFreeDeviceInfo{l:agz}(d: DevListAt(l)):<!wrt> void = "mac#XIFreeDeviceInfo"
// XI2 kurulumu: XQueryExtension Bool (0 = yok), XIQueryVersion/XISelectEvents Status (Success = basari).
fun XQueryExtension{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    name: string,
    major_opcode: &int >> int,
    first_event: &int >> int,
    first_error: &int >> int
):<!exn,!ref,!wrt> int = "mac#XQueryExtension"
fun XIQueryVersion{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    major: &int >> int,
    minor: &int >> int
):<!exn,!ref,!wrt> int = "mac#XIQueryVersion"
fun XISelectEvents{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    win: ulint,
    masks: &XIEventMask,
    num_masks: int
):<!exn,!ref,!wrt> int = "mac#XISelectEvents"
// Atom adi: Xlib'in ayirdigi `char *` (NULL = ad yok); XFree ile birakilir.
fun XGetAtomName{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    atom: ulint
):<!exn,!ref,!wrt> Ptr0 = "mac#XGetAtomName"
// XI2 cerez verisi: True kolunda RAW_LIVE yetkisi (win_x11/raw_box.sats; bellek gorunumu degil), XFreeEventData tuketir.
// Veri `cookie.data`'dadir ve yalniz win_x11/xlib_copy.sats ile `!RAW_LIVE` altinda okunur.
fun XGetEventData{ld:agz}(
    pf: !X_IO | dpy: !DisplayAt(ld),
    cookie: &XGenericEventCookie
):<!exn,!ref,!wrt> [ok:bool] (option_v(RAW_LIVE, ok) | bool(ok)) = "mac#XGetEventData"
fun XFreeEventData{ld:agz}(
    pf: !X_IO, raw: RAW_LIVE | dpy: !DisplayAt(ld),
    cookie: &XGenericEventCookie
):<!exn,!ref,!wrt> void = "mac#XFreeEventData"

// XInput2 kurulum sonucu: kalem basinci yalniz Xi2Active iken okunur; digerlerinde uygulama cekirdek isaretci
// olaylariyla (varsayilan basinc) calisir. Cagiran (window.dats) basarisizligi loglar.
datatype Xi2Init =
    | Xi2Active
    | Xi2NoExtension
    | Xi2OldVersion
    | Xi2SelectFailed

// Aygit taramasindaki dis veri retleri LOG_IO ile loglanir (event=xi2_* status=rejected); bir tarama yalniz ret
// raporu bir oncekinden farkliysa yazar (degismeyen listenin yeniden taranmasi sessizdir).
// XI2 durumu (aygit tablosu, ret raporu, uzanti kodu): dogrusal sahip (G25: surec omurlu global yok). Uygulama
// kutusu (window/window.dats) app_create'te xi2_state_new ile acar, app_destroy'da xi2_state_free ile birakir.
// Temsili yalniz win_x11/xi2.dats'ta acik.
absvtype Xi2State = ptr

fun xi2_state_new():<!wrt> Xi2State = "ext#xi2_state_new"
fun xi2_state_free(xs: Xi2State):<!wrt> void = "ext#xi2_state_free"
fun xi2_init{ld:agz}(
    pf: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    xs: !Xi2State
):<!exn,!ref,!wrt> Xi2Init = "ext#xi2_init"

// Ham XI2 olayinin sonucu: RawHandled (XI2 cerezi, verisi alindi ve islendi), RawForeign (baska uzanti ya da
// GenericEvent disi: XI2'ye ait degil), RawNoData (XI2 cerezi ama XGetEventData veri vermedi).
datatype Xi2RawOutcome =
    | RawHandled
    | RawForeign
    | RawNoData

// Uygulama yuzu: olay islenir, sonuc kapsamli eslesmeyle karsilanir (yabanci ve verisiz olay yok sayilir; durum
// degismez). Kalem/silgi basinci girdi durumuna (window/input.sats InputState) yazilir.
fun xi2_handle_raw_event{ld:agz}(
    pf: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    p_xev: &XEvent,
    now: ClockSec,
    xs: !Xi2State,
    inp: !InputState
):<!exn,!ref,!wrt> void = "ext#xi2_handle_raw_event"
// Test yuzu (tests/x11/xi2_harness.c): ayni isleme, sonuc gozlenebilir: true = RawHandled.
fun xi2_process_raw_event{ld:agz}(
    pf: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    p_xev: &XEvent,
    now: ClockSec,
    xs: !Xi2State,
    inp: !InputState
):<!exn,!ref,!wrt> bool = "ext#xi2_process_raw_event"
