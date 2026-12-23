// src/win/win.sats
// PENCERE ARA KATMANI: window/ ve gfx/ yalniz bu yuzu (ve win/win_event_pure.sats, win/image_box.sats) bilir; hicbir pencere
// sisteminin adi bu yuzden disari cikmaz. Gerceklemesi derleme zamaninda secilir (MINEPAINT_WINDOW): src/win_x11 (Xlib +
// XInput2) ya da src/win_wl (Wayland protokolu, saf ATS); oteki dizin derlenmez. Calisma zamaninda dal ya da dolayli cagri
// yoktur. Yeni bir pencere sistemi = win_<ad>/ dizini + surf_<cizim>_<ad>/ dizinleri + bayrak satiri.
//
// Kanit: pencere sistemine dokunan her islev CONN_IO'yu ODUNC alir. CONN_IO yalniz baglanti acikken vardir
// (window/window.dats app_create uretir, app_destroy tuketir). Kanitlar derlemede silinir.
//
// Yasam dongusu tipte siralidir (her deger dogrusaldir, atlanan adim derleme hatasidir):
//   win_link_open -> WinLink            baglanti
//   gfx_win_config(!WinLink) -> WinCfg  cizim yuzeyinin gerektirdigi pencere bicimi (gfx/gfx_win.sats)
//   win_window_open(!WinLink, !WinCfg)  pencere (WinId); boyut ve olcek
//   win_start(WinLink, WinId) -> WinConn  imlec, kalem; olaylar yalniz WinConn ile okunur
// Kapanis ayni adimlarin tersidir: win_stop, win_window_close, win_link_close.
staload "sys/capability.sats"
staload "sys/mem_io.sats"
staload "sys/log_io.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "ui/ui.sats"
staload "win/win_event_pure.sats"
staload "win_state.sats"

stadef CONN_IO = WIN_IO(0)
stadef ENV_FS = ENV_IO(2)   // sys/fs_io.sats FS_IO (ortam degiskenleri)

// Arka ucun tipleri; temsilleri arka ucun win_state.sats'indadir (saydam; `-IATS src/win_<ad>` ile bulunur) ve onu yalniz
// win modulu ile o pencere sisteminin surf_* dizinleri ice alir (check_modules M005).
vtypedef WinLink = WinLinkState
vtypedef WinCfg = WinCfgState
typedef WinId = WinIdState
vtypedef WinConn = WinConnState
// Okunmus ham olay (duz deger; dunya kutusunda durur: olay basina tahsis yok).
typedef WinRaw = WinRawState

// Baglanti (adresi ortam degiskenlerindedir: FS_IO). None_vt: acilamadi (nedeni arka uc loglar).
fun win_link_open(logio: !LOG_IO, fsio: !ENV_FS | ):<!exn,!ref,!wrt> Option_vt(WinLink) = "ext#win_link_open"
fun win_link_close(logio: !LOG_IO, cio: !CONN_IO | l: WinLink):<!exn,!ref,!wrt> void = "ext#win_link_close"

// Pencere. scale: HiDPI olcegi; en kucuk pencere boyutu onunla (ui/ui.sats ui_min_window_w) pencere gorunmeden once BIR
// kez yazilir. ok = false: pencere acilamadi (nedeni arka uc loglar); id yine win_window_close ile birakilir.
// Pencere basligi: en cok 40 bayt (sabittir; tipte).
typedef WinTitle = [n:nat | n <= 40] string(n)
typedef WinOpened = @{ok = bool, id = WinId, scale = ScaleRead}
fun win_window_open{w,h:pos}(
    logio: !LOG_IO, cio: !CONN_IO | l: !WinLink,
    cfg: !WinCfg,
    w: int(w),
    h: int(h),
    title: WinTitle
):<!exn,!ref,!wrt> WinOpened = "ext#win_window_open"
fun win_window_close(
    logio: !LOG_IO, cio: !CONN_IO | l: !WinLink,
    id: WinId
):<!exn,!ref,!wrt> void = "ext#win_window_close"
fun win_cfg_free(logio: !LOG_IO, cio: !CONN_IO | c: WinCfg):<!exn,!ref,!wrt> void = "ext#win_cfg_free"

// Cizim yuzeyi acildiktan sonra: imlec (goruntusu paylasilan bellekte olan arka uc MEM_IO'yu burada kullanir), kalem kurulumu
// ve olay okuma durumu.
fun win_start(
    mio: !MEM_IO, logio: !LOG_IO, cio: !CONN_IO | l: WinLink,
    id: WinId
):<!exn,!ref,!wrt> WinConn = "ext#win_start"
fun win_stop(logio: !LOG_IO, cio: !CONN_IO | c: WinConn):<!exn,!ref,!wrt> @(WinLink, WinId) = "ext#win_stop"

// --- Olaylar ---
// Bekleyen olay sayisi. @(false, 0): pencere sistemi negatif sayi verdi; cagiran loglar ve o karede olay bosaltmaz.
fun win_pending(cio: !CONN_IO, logio: !LOG_IO | c: !WinConn):<!exn,!ref,!wrt> PendingCount = "ext#win_pending"
// Karenin zamani: otomatik tekrari kendisi ureten arka uc (Wayland; X11'de sunucu uretir) suresi gelen tekrari kuyruga koyar.
fun win_tick(c: !WinConn, now: ClockSec):<!exn,!ref,!wrt> void = "ext#win_tick"
// Siradaki olay kuyruktan alinir. Yalniz win_pending'in bildirdigi sayi kadar cagrilir.
fun win_next(
    cio: !CONN_IO, logio: !LOG_IO | c: !WinConn,
    ev: &WinRaw? >> WinRaw
):<!exn,!ref,!wrt> void = "ext#win_next"
// Ham olayin tarafsiz bicimi (kanitsiz okur).
fun win_decode(c: !WinConn, ev: &WinRaw, now: ClockSec):<!exn,!ref,!wrt> WinInput = "ext#win_decode"
// Siradaki olaya tuketmeden bakis; kuyruk bossa present = false (bloklamaz).
fun win_peek(cio: !CONN_IO, logio: !LOG_IO | c: !WinConn, ev: &WinRaw? >> WinRaw?):<!exn,!ref,!wrt> PeekInfo = "ext#win_peek"
// WevPen olayinin kalem ornegi (arac ve basinc) girdi durumuna yazilir (window/input.sats InputState).
fun win_pen_sample(
    cio: !CONN_IO, logio: !LOG_IO | c: !WinConn,
    ev: &WinRaw,
    now: ClockSec,
    inp: !InputState
):<!exn,!ref,!wrt> void = "ext#win_pen_sample"
