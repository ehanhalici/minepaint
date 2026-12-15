// src/window/app_box.sats
// Pencere uygulamasi: sahipli (dogrusal) kutu. app_create bir Option_vt dondurur (basarisizsa None), app_destroy
// tuketir; diger islemler kutuyu odunc alir (!MpApp). Kutu SAYDAM bir datavtype'tir (assume yok): alanlari sahipli
// tutamaclardir (Display, GlCtx: C tutamaclari, temsilleri yalniz window.dats'ta acik; Xi2State). Kutuyu kurmak icin
// bir Display ve GlCtx gerekir ve onlari yalniz window.dats uretir (display_open / glctx_create), yani MpApp baska
// modulde uydurulamaz; kutudan alinan dogrusal tutamac yalniz window.dats'taki kapatma islemleriyle tuketilebilir.

staload "x11/x_io.sats"
staload "x11/event.sats"
staload "gl/gl_io.sats"
staload "sys/log_io.sats"
staload "window/input.sats"
staload "sys/time_units.sats"
staload "x11/display_box.sats"
staload "gl/glctx_box.sats"
staload "sys/buf.sats"
staload "x11/xlib_copy.sats"

datavtype MpApp =
    | APP_BOX of (
          Display (* dpy *),
          ulint (* win *),
          GlCtx (* glc *),
          ulint (* cursor *),
          ulint (* wm_delete *),
          Xi2State (* xi2 *)
      )

fun app_create{w,h:pos}(
    logio: !LOG_IO | w: int(w),
    h: int(h),
    title: string
):<!exn,!ref,!wrt> [ok:bool] (option_v(@(GL_IO, X_IO), ok) | option_vt(MpApp, ok)) = "ext#app_create"
// GL baglaminin birakilmasi (glXMakeCurrent(dpy, None, NULL)) basarisizsa tek satir loglanir; baglam yine yikilir.
fun app_destroy(
    logio: !LOG_IO, gio: GL_IO, xio: X_IO | app: MpApp
):<!exn,!ref,!wrt> void = "ext#app_destroy"
fun app_wm_delete(app: !MpApp):<!wrt> ulint = "ext#app_wm_delete"
// X kaynak veritabani dizgesi (XResourceManagerString; HiDPI olcegi icin `Xft.dpi`, ui/ui.sats ui_scale_parse): dizge
// varsa en cok n bayt b'ye kopyalanir (x11/xlib_copy.sats xcopy_cstr; donusu CopyRet); NULL dizgede b'ye dokunulmaz ve
// CopyOk doner (cagiran taze, sifirli tampon verir: bos dizge = satir yok). Istemci tarafi okuma (sunucuya gitmez):
// kanitsiz. Acilista bir kez (window/events.dats load_ui_scale).
fun app_resource_copy{lb:addr}{n:pos}(app: !MpApp, b: !TextAt(lb, n), n: int(n)):<!wrt> CopyRet = "ext#app_resource_copy"

// Bekleyen olay sayisi (XPending) dis veridir: sinirda bir kez dogal sayiya ayristirilir. @(false, 0) = negatif
// sayi reddedildi; cagiran (events.dats) loglar ve o karede olay bosaltmaz.
// Dolgu degeri bayrakla tipte bagli (b || n == 0; sys/arena.hats NatTry ile ayni sekil).
typedef PendingRead = [b:bool][n:nat | b || n == 0] @(bool(b), int(n))

fun app_pending(xio: !X_IO | app: !MpApp):<!exn,!ref,!wrt> PendingRead = "ext#app_pending"
// Pencerenin en kucuk boyut ipucu: genislik minw (fiziksel piksel), yukseklik 350 (S9: olcekle birlikte yazilir).
fun app_set_min_width(xio: !X_IO | app: !MpApp, minw: int):<!exn,!ref,!wrt> void = "ext#app_set_min_width"
// Siradaki olay cagiranin XEvent degiskenine okunur (XNextEvent; dunya kutusundaki alan: tahsis yok). XNextEvent'in
// bilgi tasimayan donusu (0) XlibRet olarak doner: beklenmeyen deger kabukta (events.dats) tek satir loglanir.
fun app_next_event(
    xio: !X_IO | app: !MpApp,
    ev: &XEvent? >> XEvent
):<!exn,!ref,!wrt> XlibRet = "ext#app_next_event"
fun app_swap(pf: !GL_IO | app: !MpApp):<!exn,!ref,!wrt> void = "ext#app_swap"
fun app_peek_event(
    xio: !X_IO | app: !MpApp,
    ev: &XEvent? >> XEvent
):<!exn,!ref,!wrt> XlibRet = "ext#app_peek_event"
// Kuyrukta (mode: XEventsQueued kipi) en az bir olay var mi.
fun app_has_queued(xio: !X_IO | app: !MpApp, mode: int):<!exn,!ref,!wrt> bool = "ext#app_has_queued"
// XI2 ham olayi islenir (x11/x_io.sats xi2_handle_raw_event: yabanci/verisiz olay yok sayilir); aygit verisi retleri
// LOG_IO ile loglanir. Kalem basinci girdi durumuna (window/input.sats InputState) yazilir; XI2 durumu uygulama
// kutusundadir.
fun app_process_raw(
    xio: !X_IO, logio: !LOG_IO | app: !MpApp,
    ev: &XEvent,
    now: ClockSec,
    inp: !InputState
):<!exn,!ref,!wrt> void = "ext#app_process_raw"
