// src/x11/x_io.sats
// X11 etkisi: sunucuya dokunan tum cagrilar X_IO kanitini odunc alir (kural R11: bu bildirimler yalniz burada).
// Kanit window.dats app_create'te (ekran acildiktan sonra) uretilir, app_destroy'da (ekran kapanmadan once) tuketilir.
// Olay alanlarini okuyan saf erisimciler (mp_xevent_*, mp_xvi_*) event.sats'ta kalir.
staload "sys/capability.sats"
staload "x11/display_box.sats"
staload "x11/visual_box.sats"
staload "sys/buf.sats"
staload "x11/raw_box.sats"
staload "x11/devlist.sats"
staload "sys/log_io.sats"
staload "window/input.sats"

stadef X_IO = CAP(KIND_X, 0)

fun mp_x_open_display(): ptr = "mac#"

fun mp_x_create_colormap(pf: !X_IO | dpy: !Display, root: ulint, vi: !Vis): ulint = "mac#"
fun mp_x_create_window(
    pf: !X_IO | dpy: !Display,
    root: ulint,
    w: uint,
    h: uint,
    vi: !Vis,
    mask: ulint,
    swa: !SwaBuf
): ulint = "mac#"
fun XStoreName(pf: !X_IO | dpy: !Display, w: ulint, name: string): int = "mac#"
fun XInternAtom(pf: !X_IO | dpy: !Display, name: string, only_if_exists: int): ulint = "mac#"
fun XSetWMProtocols(pf: !X_IO | dpy: !Display, w: ulint, atoms: ptr, n: int): int = "mac#"
fun XSetWMNormalHints(pf: !X_IO | dpy: !Display, w: ulint, hints: !HintsBuf): void = "mac#"
fun XCreateFontCursor(pf: !X_IO | dpy: !Display, shape: uint): ulint = "mac#"
fun XFreeCursor(pf: !X_IO | dpy: !Display, cursor: ulint): int = "mac#"
fun XPending(pf: !X_IO | dpy: !Display): int = "mac#"
fun XNextEvent(pf: !X_IO | dpy: !Display, ev: !XEvBuf): int = "mac#"
fun XPeekEvent(pf: !X_IO | dpy: !Display, ev: !XEvBuf): int = "mac#"
fun XEventsQueued(pf: !X_IO | dpy: !Display, mode: int): int = "mac#"
fun XFree(pf: !X_IO | p: ptr): int = "mac#"
fun mp_x_map_window(pf: !X_IO | d: !Display, w: ulint): void = "mac#"
fun mp_x_define_cursor(pf: !X_IO | d: !Display, w: ulint, c: ulint): void = "mac#"
fun mp_x_destroy_window(pf: !X_IO | d: !Display, w: ulint): void = "mac#"
fun mp_x_close_display(pf: !X_IO | d: Display): void = "mac#"

fun c_xi2_query_extension(pf: !X_IO | dpy: !Display, opcode: ptr): int = "mac#xi2_query_extension"
fun c_xi2_query_version(
    pf: !X_IO | dpy: !Display,
    maj: int,
    min: int
): int = "mac#xi2_query_version"
fun c_xi2_select_root_events(pf: !X_IO | dpy: !Display): int = "mac#xi2_select_root_events"
fun c_xi2_query_devices(pf: !X_IO | dpy: !Display, num: ptr): ptr = "mac#xi2_query_devices"
fun c_xi2_device_class_val_label{n:pos}(
    pf: !X_IO | dpy: !Display,
    devs: !DevList,
    dev_idx: int,
    class_idx: int,
    buf: !Text(n) >> TextRaw(n),
    bufsz: int(n)
): int = "mac#xi2_device_class_val_label"
fun c_xi2_cookie_get_data(
    pf: !X_IO | dpy: !Display,
    ev: !XEvBuf
): [ok:bool] (option_v(RAW_LIVE, ok) | bool(ok)) = "mac#xi2_cookie_get_data"
fun c_xi2_cookie_free_data(
    pf: !X_IO, raw: RAW_LIVE | dpy: !Display,
    ev: !XEvBuf
): void = "mac#xi2_cookie_free_data"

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
// Temsili yalniz x11/xi2.dats'ta acik.
absvtype Xi2State = ptr
fun xi2_state_new(): Xi2State = "ext#xi2_state_new"
fun xi2_state_free(xs: Xi2State): void = "ext#xi2_state_free"
fun xi2_init(pf: !X_IO, logio: !LOG_IO | dpy: !Display, xs: !Xi2State): Xi2Init = "ext#xi2_init"
// true: olay XI2 cerezi idi ve verisi islendi; false: baska uzanti ya da verisiz cerez (olay yok sayilir).
// Kalem/silgi basinci girdi durumuna (window/input.sats InputState) yazilir.
fun xi2_process_raw_event(
    pf: !X_IO, logio: !LOG_IO | dpy: !Display,
    p_xev: !XEvBuf,
    now: double,
    xs: !Xi2State,
    inp: !InputState
): bool = "ext#xi2_process_raw_event"
