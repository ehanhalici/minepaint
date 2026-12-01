// src/window/app_box.sats
// Pencere uygulamasi: sahipli (dogrusal) tutamac. app_create bir Option_vt dondurur (basarisizsa None),
// app_destroy tuketir; diger islemler tutamaci odunc alir (!MpApp). Tek `assume` window.dats icindedir.

staload "x11/x_io.sats"
staload "sys/buf.sats"
staload "sys/capability.sats"
staload "gl/gl_io.sats"
staload "sys/log_io.sats"
staload "window/input.sats"

absvtype MpApp = ptr

fun app_create{w,h:pos}(
    logio: !LOG_IO | w: int(w),
    h: int(h),
    title: string
): [ok:bool] (option_v(@(GL_IO, X_IO), ok) | option_vt(MpApp, ok)) = "ext#app_create"
fun app_destroy(gio: GL_IO, xio: X_IO | app: MpApp): void = "ext#app_destroy"
fun app_wm_delete(app: !MpApp): ulint = "ext#app_wm_delete"
// Bekleyen olay sayisi (XPending) dis veridir: sinirda bir kez dogal sayiya ayristirilir. @(false, 0) = negatif
// sayi reddedildi; cagiran (events.dats) loglar ve o karede olay bosaltmaz.
typedef PendingRead = @(bool, [n:nat] int(n))
fun app_pending(xio: !X_IO | app: !MpApp): PendingRead = "ext#app_pending"
fun app_next_event(xio: !X_IO | app: !MpApp, ev: !XEvBuf): void = "ext#app_next_event"
fun app_swap(pf: !GL_IO | app: !MpApp): void = "ext#app_swap"
fun app_peek_event(xio: !X_IO | app: !MpApp, ev: !XEvBuf): void = "ext#app_peek_event"
// Kuyrukta (mode: XEventsQueued kipi) en az bir olay var mi.
fun app_has_queued(xio: !X_IO | app: !MpApp, mode: int): bool = "ext#app_has_queued"
// true: XI2 cerezi islendi (xi2_process_raw_event); aygit verisi retleri LOG_IO ile loglanir.
// Kalem basinci girdi durumuna (window/input.sats InputState) yazilir; XI2 durumu uygulama kutusundadir.
fun app_process_raw(
    xio: !X_IO, logio: !LOG_IO | app: !MpApp,
    ev: !XEvBuf,
    now: double,
    inp: !InputState
): bool = "ext#app_process_raw"
