// src/window/window.dats
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

staload "sys/ret.sats"
staload "x11/event.sats"
staload "x11/display_box.sats"
staload "sys/time_units.sats"
staload "window/app_box.sats"
staload "x11/visual_box.sats"
staload "gl/glctx_box.sats"
staload "x11/x_io.sats"
staload "gl/glx.sats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "gl/gl_io.sats"
staload "x11/xlib_copy.sats"
staload "sys/buf.sats"
staload "ui/ui.sats"

// Sahipli (dogrusal) C kaynaklari: ekran (DisplayAt), GLX baglami (GlCtxAt), GLX gorsel bilgisi (VisAt). `assume` YOKTUR:
// tipler soyut ve adres indekslidir; kurucu C baglamalari `[l:agez]` verir (x11/x_io.sats, gl/glx.sats), NULL olmama
// prelude C testiyle (`*_isnot_null`, bool(l > null)) ayrilir, NULL tutamac `*_drop_null` ile tuketilir, yikicilar
// `{l:agz}` tuketir. Kayit (MpApp) dogrusal tutamaclari tutar; odunc islemleri kutuyu `@APP_BOX` ile acip `!` verir.
// GUVENILEN (tipte degil): baglanan C islevlerinin sozlesmesi (XOpenDisplay/glXChooseVisual/glXCreateContext NULL ya da
// gecerli tutamac dondurur; yikicilar tutamaci birakir). Hata yollarinda kaynak sizdirmak derleme hatasidir.

// Uygulama kutusu (MpApp, window/app_box.sats) saydam bir datavtype'tir. app_assemble kutuyu ayirir, app_destroy
// kaynaklari (imlec, baglam, pencere, ekran, XI2 durumu) birakip kutuyu `~` ile serbest birakir. XI2 durumu
// (Xi2State) dogrusal alandir: kutuyla birlikte yasar ve app_destroy'da xi2_state_free ile birakilir (G25).

// Pencere etki kanitlari (sys/capability.sats WIN_IO): temsil yalniz bu dosyada acik (G03 tek sahip) ve yerel bir
// dataview'dur: EFF_X yalniz display_open'da (ekran gercekten acildiginda), EFF_GL yalniz glctx_create'te (baglam
// gercekten olustugunda) uretilir; display_close / glctx_destroy tuketir. Tur indeksi dataview'dadir: bu dosyada da
// X_IO ile GL_IO birbirinin yerine gecmez.
// DEGISMEZ: WIN_IO(0) (X_IO) var <=> ekran acik; WIN_IO(1) (GL_IO) var <=> GL baglami olusturulmus ve gecerli.
// INDIRGENEMEZ: kanitin yalniz kaynagi acan islevde uretilebilmesi icin view'un temsili sahip disinda gizli olmalidir;
// .sats'ta adlandirilan bir tipin kuruculari ATS'te ancak abstype + assume ile gizlenir (saydam dataview'un
// kurucusu her ice alana acik olurdu). Iki sahip (window, effect_root) icin iki view, ikisi icin iki assume.
dataview win_eff(int) =
    | EFF_X(0) of ()
    | EFF_GL(1) of ()

assume WIN_IO(k:int) = win_eff(k)

macdef XC_CROSSHAIR = $extval(uint, "XC_crosshair")

// FocusChangeMask: odak kaybi (FocusOut) bosluk ve basili tuslari birakir (window/step_pure.dats on_focus_out; S3).
fn event_mask():<> lint =
    $extval(
        lint,
        "(ExposureMask | KeyPressMask | KeyReleaseMask | ButtonPressMask | ButtonReleaseMask | PointerMotionMask | StructureNotifyMask | FocusChangeMask)"
    )

// Bilgi tasimayan Xlib donusleri (x11/x_io.sats XlibRet): beklenen deger devam, baska deger tipli sonuc; kabuk tek
// satir loglar. XStoreName/XFree/XFreeCursor/XMapWindow/XDefineCursor/XDestroyWindow/XPeekEvent 1, XNextEvent ve
// XCloseDisplay 0 dondurur (libX11 kaynagi).
fn xlib_ret_one(r: int):<> XlibRet =
    if r = 1 then
        XlibRetExpected()
    else
        XlibRetUnexpected()

// r bir C donus degeridir (bayrak degil): beklenen 0 ile karsilastirilip tipli sonuca cevrilir.
fn xlib_ret_zero(r: int):<> XlibRet =
    if r = 0 then
        XlibRetExpected()
    else
        XlibRetUnexpected()

fn report_xlib_ret(logio: !LOG_IO | f: XlibRet, line: string):<!exn,!ref,!wrt> void =
    case+ f of
    | XlibRetExpected() => ()
    | XlibRetUnexpected() => log_error(logio | line)

// x11/xlib_copy.sats: memcpy donusu hedef degilse (ISO C'de olmaz) tek satir.
fn report_copy(logio: !LOG_IO | f: CopyRet):<!exn,!ref,!wrt> void =
    case+ f of
    | CopyOk() => ()
    | CopyOdd() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"xlib_copy\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
        )

// Pencere boyutu tipte pozitiftir: uint'e donusum (g1int2uint, {i:nat}) daraltma degildir.
// Pencere ozellikleri yigindaki bir XSetWindowAttributes'tur (tahsis yok); XCreateWindow yalniz maskedeki alanlari okur.
// Gorselin `visual` ve `depth` alanlari XVisualInfo degerine kopyalanir (x11/xlib_copy.sats; Vis tutamaci dogrusal kalir).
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

// Claim: X_IO kaniti yalniz ekran gercekten acildiginda uretilir; display_close kaniti tuketir. Acilamayan ekranin NULL
// tutamaci display_drop_null ile tuketilir (kaynak degildir).
fn display_open():<!exn,!ref,!wrt> [ok:bool] (option_v(X_IO, ok) | option_vt(Display, ok)) = let
    val d = XOpenDisplay(the_null_ptr)
in
    if display_isnot_null(d) then
        (Some_v(EFF_X()) | Some_vt(d))
    else if display_drop_null(d) then
        (None_v() | None_vt())
    else
        (None_v() | None_vt())
end

fn display_close(logio: !LOG_IO, xio: X_IO | d: Display):<!exn,!ref,!wrt> void = let
    val r = XCloseDisplay(xio | d)
    prval EFF_X() = xio
in
    report_xlib_ret(
        logio | xlib_ret_zero(r),
        "{\"level\":\"warn\",\"event\":\"x_close_display\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )
end

fn vis_choose(d: !Display, screen: int):<!exn,!ref,!wrt> Option_vt(Vis) = let
    var att = @[int][5] (GLX_RGBA, GLX_DEPTH_SIZE, 16, GLX_DOUBLEBUFFER, 0)
    val vi = glXChooseVisual(d, screen, addr@ att)
in
    if vis_isnot_null(vi) then
        Some_vt(vi)
    else if vis_drop_null(vi) then
        None_vt()
    else
        None_vt()
end

fn vis_release(logio: !LOG_IO, xio: !X_IO | v: Vis):<!exn,!ref,!wrt> void =
    report_xlib_ret(
        logio | xlib_ret_one(vis_free(xio | v)),
        "{\"level\":\"warn\",\"event\":\"x_free\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )

// Claim: GL_IO kaniti yalniz baglam gercekten olusturuldugunda uretilir; glctx_destroy kaniti tuketir.
fn glctx_create(
    d: !Display,
    v: !Vis
):<!exn,!ref,!wrt> [ok:bool] (option_v(GL_IO, ok) | option_vt(GlCtx, ok)) = let
    val c = glXCreateContext(d, v, the_null_ptr, GL_TRUE)
in
    if glctx_isnot_null(c) then
        (Some_v(EFF_GL()) | Some_vt(c))
    else if glctx_drop_null(c) then
        (None_v() | None_vt())
    else
        (None_v() | None_vt())
end

fn glctx_destroy(gio: GL_IO | d: !Display, c: GlCtx):<!exn,!ref,!wrt> void = let
    val () = glXDestroyContext(d, c)
    prval EFF_GL() = gio
in
    ()
end

fn destroy_window(logio: !LOG_IO, xio: !X_IO | d: !Display, win: ulint):<!exn,!ref,!wrt> void =
    report_xlib_ret(
        logio | xlib_ret_one(XDestroyWindow(xio | d, win)),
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

vtypedef AppResult = [ok:bool] (option_v(@(GL_IO, X_IO), ok) | option_vt(MpApp, ok))

// --- app_create hata yollari: her yol o ana kadar edinilen kaynaklari ters sirada birakir ---
fn app_fail(logio: !LOG_IO | xio: X_IO, d: Display):<!exn,!ref,!wrt> AppResult = let
    val () = display_close(logio, xio | d)
in
    (None_v() | None_vt())
end

fn app_fail_ctx(
    logio: !LOG_IO | xio: X_IO,
    d: Display,
    vi: Vis,
    win: ulint
):<!exn,!ref,!wrt> AppResult = let
    val () = log_error(
        logio |
        "{\"level\":\"error\",\"event\":\"glx_context\",\"status\":\"failed\",\"reason\":\"create_failed\",\"fallback\":\"app_create_aborted\"}"
    )
    val () = vis_release(logio, xio | vi)
    val () = destroy_window(logio, xio | d, win)
in
    app_fail(logio | xio, d)
end

// Baglam olustu ama etkinlestirilemedi: GL cagrilari gecersiz olurdu; baglam ve pencere birakilir.
fn app_fail_current(
    logio: !LOG_IO | xio: X_IO,
    gio: GL_IO,
    d: Display,
    c: GlCtx,
    win: ulint
):<!exn,!ref,!wrt> AppResult = let
    val () = log_error(
        logio |
        "{\"level\":\"error\",\"event\":\"glx_make_current\",\"status\":\"failed\",\"reason\":\"make_current_failed\",\"fallback\":\"app_create_aborted\"}"
    )
    val () = glctx_destroy(gio | d, c)
    val () = destroy_window(logio, xio | d, win)
in
    app_fail(logio | xio, d)
end

// Baglam etkin: imlec, XInput2 ve sahipli uygulama kaydi.
fn app_assemble(
    logio: !LOG_IO | xio: X_IO,
    gio: GL_IO,
    d: Display,
    c: GlCtx,
    win: ulint,
    wm: ulint,
    sr: ScaleRead
):<!exn,!ref,!wrt> AppResult = let
    val cursor = init_cursor(logio, xio | d, win)
    val xs = xi2_state_new()
    val () = xi2_report(logio | xi2_init(xio, logio | d, xs))
    val app = APP_BOX(d, win, c, cursor, wm, xs, sr)
in
    (Some_v(@(gio, xio)) | Some_vt(app))
end

fn app_finish(
    logio: !LOG_IO | xio: X_IO,
    gio: GL_IO,
    d: Display,
    c: GlCtx,
    vi: Vis,
    win: ulint,
    wm: ulint,
    sr: ScaleRead
):<!exn,!ref,!wrt> AppResult = let
    val current = ret_nonzero(glXMakeCurrent(d, win, c))
    val () = vis_release(logio, xio | vi)
in
    if current then
        app_assemble(logio | xio, gio, d, c, win, wm, sr)
    else
        app_fail_current(logio | xio, gio, d, c, win)
end

fn app_with_visual{w,h:pos}(
    logio: !LOG_IO | xio: X_IO,
    d: Display,
    vi: Vis,
    root: ulint,
    w: int(w),
    h: int(h),
    title: string
):<!exn,!ref,!wrt> AppResult = let
    // S9: olcek pencereden once okunur; en kucuk genislik olcekli dock + 200 piksel tuval (ui_min_window_w)
    val sr = read_ui_scale(d)
    val win = create_window_with_hints(logio, xio | d, root, vi, w, h, ui_min_window_w(sr.q), title)
    val wm = setup_wm_protocols(logio, xio | d, win)
    val (pf | r) = glctx_create(d, vi)
in
    case+ r of
    | ~None_vt() => let
            prval None_v() = pf
        in
            app_fail_ctx(logio | xio, d, vi, win)
        end
    | ~Some_vt(c) => let
            prval Some_v(gio) = pf
        in
            app_finish(logio | xio, gio, d, c, vi, win, wm, sr)
        end
end

fn app_with_display{w,h:pos}(
    logio: !LOG_IO | xio: X_IO,
    d: Display,
    w: int(w),
    h: int(h),
    title: string
):<!exn,!ref,!wrt> AppResult = let
    val screen = XDefaultScreen(d)
    val root = XRootWindow(d, screen)
in
    case+ vis_choose(d, screen) of
    | ~None_vt() => let
            val () = log_error(
                logio |
                "{\"level\":\"error\",\"event\":\"glx_visual\",\"status\":\"failed\",\"reason\":\"no_matching_visual\",\"fallback\":\"app_create_aborted\"}"
            )
        in
            app_fail(logio | xio, d)
        end
    | ~Some_vt(vi) => app_with_visual(logio | xio, d, vi, root, w, h, title)
end

implement app_create(logio | w, h, title) = let
    val (pf | r) = display_open()
in
    case+ r of
    | ~None_vt() => let
            prval None_v() = pf
            val () = log_error(
                logio |
                "{\"level\":\"error\",\"event\":\"x11_display\",\"status\":\"failed\",\"reason\":\"open_failed\",\"fallback\":\"app_create_aborted\"}"
            )
        in
            (None_v() | None_vt())
        end
    | ~Some_vt(d) => let
            prval Some_v(xio) = pf
        in
            app_with_display(logio | xio, d, w, h, title)
        end
end

implement app_destroy(logio, gio, xio | app) = let
    val+ ~APP_BOX(d, win, c, cursor, _, xs, _) = app
    val () = xi2_state_free(xs)
    val () = report_xlib_ret(
        logio | xlib_ret_one(XFreeCursor(xio | d, cursor)),
        "{\"level\":\"warn\",\"event\":\"x_free_cursor\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )
    // glXMakeCurrent(dpy, None, NULL) basarisizligi (Bool False: baglanti/surucu hatasi) gorunur ret olarak loglanir;
    // geri donus yolu yoktur, baglam yine yikilir (glXDestroyContext baglami gecerli olmayinca erteler).
    val released = ret_nonzero(glXMakeCurrentNone(d, 0UL, the_null_ptr))
    val () =
        if released then
            ()
        else
            log_error(
                logio |
                "{\"level\":\"warn\",\"event\":\"glx_release\",\"status\":\"rejected\",\"reason\":\"make_current_none_failed\",\"fallback\":\"destroy_context\"}"
            )
    val () = glctx_destroy(gio | d, c)
    val () = destroy_window(logio, xio | d, win)
in
    display_close(logio, xio | d)
end

implement app_ui_scale(app) = let
    val+ @APP_BOX(_, _, _, _, _, _, sr) = app
    val r = sr
    prval () = fold@(app)
in
    r
end

implement app_wm_delete(app) = let
    val+ @APP_BOX(_, _, _, _, wm, _, _) = app
    val r = wm
    prval () = fold@(app)
in
    r
end

// Odunc islemleri: kutu `@APP_BOX` ile acilir, tutamac `!Display` olarak verilir, kutu fold@ ile kapanir (kopya yok).
implement app_pending(xio | app) = let
    val+ @APP_BOX(d, _, _, _, _, _, _) = app
    val n = XPending(xio | d)
    prval () = fold@(app)
in
    nat_try(n)
end

implement app_next_event(xio | app, ev) = let
    val+ @APP_BOX(d, _, _, _, _, _, _) = app
    val r = XNextEvent(xio | d, ev)
    prval () = fold@(app)
in
    xlib_ret_zero(r)
end

implement app_peek_event(xio | app, ev) = let
    val+ @APP_BOX(d, _, _, _, _, _, _) = app
    val r = XPeekEvent(xio | d, ev)
    prval () = fold@(app)
in
    xlib_ret_one(r)
end

implement app_has_queued(xio | app, mode) = let
    val+ @APP_BOX(d, _, _, _, _, _, _) = app
    val n = XEventsQueued(xio | d, mode)
    prval () = fold@(app)
in
    ret_pos(n)
end

implement app_process_raw(xio, logio | app, ev, now, inp) = let
    val+ @APP_BOX(d, _, _, _, _, xs, _) = app
    val () = xi2_handle_raw_event(xio, logio | d, ev, now, xs, inp)
    prval () = fold@(app)
in
    ()
end

implement app_swap(pf | app) = let
    val+ @APP_BOX(d, w, _, _, _, _, _) = app
    val () = glXSwapBuffers(d, w)
    prval () = fold@(app)
in
    ()
end
