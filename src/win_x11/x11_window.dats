// src/win_x11/x11_window.dats
// X11 arka ucunun pencere yasam dongusu (yuz: win/win.sats): ekran, pencere, olcek, imlec, XInput2 kurulumu. Ekran
// (DisplayAt) ve gorsel (VisAt) sahipli C tutamaclaridir: kurucu baglamalar `[l:agez]` verir (win_x11/x_io.sats), NULL
// olmama prelude C testiyle (`*_isnot_null`, bool(l > null)) ayrilir, NULL tutamac `*_drop_null` ile tuketilir, yikicilar
// `{l:agz}` tuketir. GUVENILEN (tipte degil): baglanan C islevlerinin sozlesmesi (XOpenDisplay NULL ya da gecerli tutamac
// dondurur; yikicilar tutamaci birakir). Hata yollarinda kaynak sizdirmak derleme hatasidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"

staload "sys/ret.sats"
staload "sys/buf.sats"
staload "sys/log_io.sats"
staload "ui/ui.sats"
staload "win_x11/event.sats"
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"
staload "win_x11/x_io.sats"
staload "win_x11/xlib_copy.sats"
staload "win_x11/xlib_ret.sats"
staload "win/win.sats"
staload "win_state.sats"

macdef XC_CROSSHAIR = $extval(uint, "XC_crosshair")

// FocusChangeMask: odak kaybi (FocusOut) bosluk ve basili tuslari birakir (window/step_pure.dats on_focus_out; S3).
fn event_mask():<> lint =
    $extval(
        lint,
        "(ExposureMask | KeyPressMask | KeyReleaseMask | ButtonPressMask | ButtonReleaseMask | PointerMotionMask | StructureNotifyMask | FocusChangeMask)"
    )

// win_x11/xlib_copy.sats: memcpy donusu hedef degilse (ISO C'de olmaz) tek satir.
fn report_copy(logio: !LOG_IO | f: CopyRet):<!exn,!ref,!wrt> void =
    case+ f of
    | CopyOk() => ()
    | CopyOdd() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"xlib_copy\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
        )

// Pencere boyutu tipte pozitiftir: uint'e donusum (g1int2uint, {i:nat}) daraltma degildir.
// Pencere ozellikleri yigindaki bir XSetWindowAttributes'tur (tahsis yok); XCreateWindow yalniz maskedeki alanlari okur.
// Gorselin `visual` ve `depth` alanlari XVisualInfo degerine kopyalanir (win_x11/xlib_copy.sats; Vis tutamaci dogrusal kalir).
fn create_window{w,h:pos}(
    logio: !LOG_IO, xio: !X_IO | dpy: !Display,
    root: ulint,
    vi: !Vis,
    w: int(w),
    h: int(h)
):<!exn,!ref,!wrt> ulint = let
    var info: XVisualInfo
    val () = report_copy(logio | xcopy_visual_info(info, vis_addr(vi, i2sz(0))))
    val cmap = XCreateColormap(xio | dpy, root, info.visual, $extval(int, "AllocNone"))
    var swa: XSetWindowAttributes
    val () = swa.colormap := cmap
    val () = swa.event_mask := event_mask()
in
    XCreateWindow(
        xio | dpy,
        root,
        0,
        0,
        g1int2uint_int_uint(w),
        g1int2uint_int_uint(h),
        0U,
        info.depth,
        $extval(uint, "InputOutput"),
        info.visual,
        $extval(ulint, "(CWColormap | CWEventMask)"),
        swa
    )
end

// Boyut ipuclari: yalniz en kucuk boyut (PMinSize); XSetWMNormalHints tum alanlari mulke kopyaladigi icin digerleri 0.
// En kucuk genislik arayuz olcegine baglidir (S9: dock ui_dock_px(q) fiziksel piksel + 200 piksel tuval; q = 4'te 450).
// Olcek pencereden once okunur (read_ui_scale) ve ipucu XMapWindow'dan once BIR kez yazilir (create_window_with_hints).
fn set_min_size(xio: !X_IO | dpy: !Display, win: ulint, minw: int):<!exn,!ref,!wrt> void = let
    var hints: XSizeHints
    val () = hints.flags := $extval(lint, "PMinSize")
    val () = hints.x := 0
    val () = hints.y := 0
    val () = hints.width := 0
    val () = hints.height := 0
    val () = hints.min_width := minw
    val () = hints.min_height := 350
    val () = hints.max_width := 0
    val () = hints.max_height := 0
    val () = hints.width_inc := 0
    val () = hints.height_inc := 0
    val () = hints.min_aspect.x := 0
    val () = hints.min_aspect.y := 0
    val () = hints.max_aspect.x := 0
    val () = hints.max_aspect.y := 0
    val () = hints.base_width := 0
    val () = hints.base_height := 0
    val () = hints.win_gravity := 0
    val () = XSetWMNormalHints(xio | dpy, win, hints)
in
    ()
end

// HiDPI olcegi (S9: pencereden once, app_create'te bir kez): X kaynak dizgesi (XResourceManagerString; Display'e aittir,
// birakilmaz) gecici bir Text(XRM_CAP) tamponuna kopyalanir, saf ayristiriciya verilir (ui/ui.sats ui_scale_parse);
// tampon hemen birakilir. NULL dizge bos tampon = satir yok. Kopyanin beklenmeyen donusu (CopyOdd; strncpy hedefi
// dondurmedi) dizge okunamadi sayilir (xft_dpi_missing). Sonuc kutuda tasinir; ret logu kabuktadir (events.dats load_ui_scale).
// resource_copy: dizge NULL degilse en cok n bayt b'ye kopyalanir (adres indeksli tip: NULL kopyaya verilemez); NULL'da
// b'ye dokunulmaz, CopyOk (taze sifirli tampon: bos dizge).
fn resource_copy{lb:addr}{n:pos}(dpy: !Display, b: !TextAt(lb, n), n: int(n)):<!wrt> CopyRet = let
    val p = XResourceManagerString(dpy)
in
    if ptr_isnot_null(p) then xcopy_cstr(b, p, n) else CopyOk()
end

fn read_ui_scale(dpy: !Display):<!exn,!ref,!wrt> ScaleRead = let
    val b = text_new(XRM_CAP)
    val v = (
        case+ resource_copy(dpy, b, XRM_CAP) of
        | CopyOk() => ui_scale_parse(b, XRM_CAP)
        | CopyOdd() => ui_scale_missing()
    ): ScaleRead
    val () = text_free(b)
in
    v
end

// Pencere kurulumu: olustur, en kucuk boyut ipucu (eslemeden once; pencere yoneticisi ilk eslemede okur), ekrana esle,
// baslik.
fn create_window_with_hints{w,h:pos}(
    logio: !LOG_IO, xio: !X_IO | dpy: !Display,
    root: ulint,
    vi: !Vis,
    w: int(w),
    h: int(h),
    minw: int,
    title: string
):<!exn,!ref,!wrt> ulint = let
    val win = create_window(logio, xio | dpy, root, vi, w, h)
    val () = set_min_size(xio | dpy, win, minw)
    val () = report_xlib_ret(
        logio | xlib_ret_one(XMapWindow(xio | dpy, win)),
        "{\"level\":\"warn\",\"event\":\"x_map_window\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )
    val () = report_xlib_ret(
        logio | xlib_ret_one(XStoreName(xio | dpy, win, title)),
        "{\"level\":\"warn\",\"event\":\"x_store_name\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )
in
    win
end

// WM_DELETE_WINDOW kaydi: basarisizsa pencere yoneticisi kapatma dugmesi baglantiyi keser (oturum kaydi
// atlanir); bu bir ret degil kurulum uyarisidir, Escape ile cikis calismaya devam eder.
fn setup_wm_protocols(
    logio: !LOG_IO, xio: !X_IO | dpy: !Display,
    win: ulint
):<!exn,!ref,!wrt> ulint = let
    val wm = XInternAtom(xio | dpy, "WM_DELETE_WINDOW", 0)
    var proto: ulint = wm
    val ok = XSetWMProtocols(xio | dpy, win, addr@ proto, 1)
    val () =
        if ret_zero(ok) then
            log_error(
                logio |
                "{\"level\":\"warn\",\"event\":\"wm_protocols\",\"status\":\"failed\",\"reason\":\"set_protocols_failed\",\"fallback\":\"escape_key_only\"}"
            )
        else
            ()
in
    wm
end

// Acilamayan ekranin NULL tutamaci display_drop_null ile tuketilir (kaynak degildir).
fn display_missing(logio: !LOG_IO | ):<!exn,!ref,!wrt> Option_vt(WinLink) = let
    val () = log_error(
        logio |
        "{\"level\":\"error\",\"event\":\"x11_display\",\"status\":\"failed\",\"reason\":\"open_failed\",\"fallback\":\"app_create_aborted\"}"
    )
in
    None_vt()
end

implement win_link_open(logio, fsio | ) = let
    val d = XOpenDisplay(the_null_ptr)
in
    if display_isnot_null(d) then
        Some_vt(d)
    else if display_drop_null(d) then
        display_missing(logio | )
    else
        display_missing(logio | )
end

implement win_link_close(logio, xio | d) =
    report_xlib_ret(
        logio | xlib_ret_zero(XCloseDisplay(xio | d)),
        "{\"level\":\"warn\",\"event\":\"x_close_display\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )

implement win_cfg_free(logio, xio | v) =
    report_xlib_ret(
        logio | xlib_ret_one(vis_free(xio | v)),
        "{\"level\":\"warn\",\"event\":\"x_free\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )

implement win_window_close(logio, xio | d, id) =
    report_xlib_ret(
        logio | xlib_ret_one(XDestroyWindow(xio | d, id.win)),
        "{\"level\":\"warn\",\"event\":\"x_destroy_window\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )

fn init_cursor(logio: !LOG_IO, xio: !X_IO | dpy: !Display, win: ulint):<!exn,!ref,!wrt> ulint = let
    val cursor = XCreateFontCursor(xio | dpy, XC_CROSSHAIR)
    val () = report_xlib_ret(
        logio | xlib_ret_one(XDefineCursor(xio | dpy, win, cursor)),
        "{\"level\":\"warn\",\"event\":\"x_define_cursor\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )
in
    cursor
end

// XInput2 kurulumu: basarisizlik olumcul degildir; uygulama cekirdek isaretci olaylari ve varsayilan basincla
// calisir (fallback=core_pointer). Neden tek satirda loglanir.
fn xi2_report(logio: !LOG_IO | r: Xi2Init):<!exn,!ref,!wrt> void =
    case+ r of
    | Xi2Active() => ()
    | Xi2NoExtension() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"xi2_init\",\"status\":\"failed\",\"reason\":\"no_extension\",\"fallback\":\"core_pointer\"}"
        )
    | Xi2OldVersion() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"xi2_init\",\"status\":\"failed\",\"reason\":\"version_below_2_0\",\"fallback\":\"core_pointer\"}"
        )
    | Xi2SelectFailed() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"xi2_init\",\"status\":\"failed\",\"reason\":\"select_events\",\"fallback\":\"core_pointer\"}"
        )

// S9: olcek pencereden once okunur; en kucuk genislik olcekli dock + 200 piksel tuval (ui_min_window_w).
implement win_window_open(logio, xio | d, vi, w, h, title) = let
    val root = XRootWindow(d, XDefaultScreen(d))
    val sr = read_ui_scale(d)
    val win = create_window_with_hints(logio, xio | d, root, vi, w, h, ui_min_window_w(sr.q), title)
    val wm = setup_wm_protocols(logio, xio | d, win)
in
    @{ok = true, id = @{win = win, wm_delete = wm}, scale = sr}
end

implement win_start(mio, logio, xio | d, id) = let
    val cursor = init_cursor(logio, xio | d, id.win)
    val xs = xi2_state_new()
    val () = xi2_report(logio | xi2_init(xio, logio | d, xs))
in
    WIN_X11(d, id, cursor, xs)
end

implement win_stop(logio, xio | c) = let
    val+ ~WIN_X11(d, id, cursor, xs) = c
    val () = xi2_state_free(xs)
    val () = report_xlib_ret(
        logio | xlib_ret_one(XFreeCursor(xio | d, cursor)),
        "{\"level\":\"warn\",\"event\":\"x_free_cursor\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )
in
    @(d, id)
end
