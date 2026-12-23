// src/win_x11/x11_events.dats
// X11 arka ucunun olay yarisi (yuz: win/win.sats): kuyruk, ham XEvent'in BIR kez cozulmesi, kalem ornegi. X sabitleri yalniz
// buradadir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

staload "sys/ret.sats"
staload "sys/log_io.sats"
staload "sys/time_units.sats"
staload "sys/nzfloat.sats"
staload "window/input.sats"
staload "win_x11/event.sats"
staload "win_x11/display_box.sats"
staload "win_x11/x_io.sats"
staload "win_x11/xlib_ret.sats"
staload "win/win_event_pure.sats"
staload "win/win.sats"
staload "win_state.sats"

macdef ConfigureNotify = $extval(int, "ConfigureNotify")
macdef ClientMessage = $extval(int, "ClientMessage")
macdef KeyPress = $extval(int, "KeyPress")
macdef KeyRelease = $extval(int, "KeyRelease")
macdef ButtonPress = $extval(int, "ButtonPress")
macdef ButtonRelease = $extval(int, "ButtonRelease")
macdef MotionNotify = $extval(int, "MotionNotify")
macdef GenericEvent = $extval(int, "GenericEvent")
macdef FocusOut = $extval(int, "FocusOut")
macdef Expose = $extval(int, "Expose")
macdef XK_Escape = $extval(ulint, "XK_Escape")
macdef XK_space = $extval(ulint, "XK_space")
macdef XK_z = $extval(ulint, "XK_z")
macdef ControlMask = $extval(uint, "ControlMask")
macdef ShiftMask = $extval(uint, "ShiftMask")
macdef Button1Mask = $extval(uint, "Button1Mask")
macdef Button2Mask = $extval(uint, "Button2Mask")
macdef Button3Mask = $extval(uint, "Button3Mask")
macdef QueuedAfterReading = $extval(int, "QueuedAfterReading")

// --- Cozme: ham XEvent alanlari -> WinInput (kanitsiz salt okurlar; X sabitleri yalniz burada) ---
// X olay turu sinirda BIR kez tipli ture cozulur.
fn xev_kind_of(t: int):<> WinEvKind =
    if t = ConfigureNotify then
        WevConfigure()
    else if t = ClientMessage then
        WevClient()
    else if t = KeyPress then
        WevKeyPress()
    else if t = KeyRelease then
        WevKeyRelease()
    else if t = GenericEvent then
        WevPen()
    else if t = ButtonPress then
        WevButtonPress()
    else if t = ButtonRelease then
        WevButtonRelease()
    else if t = MotionNotify then
        WevMotion()
    else if t = FocusOut then
        WevFocusOut()
    else if t = Expose then
        WevExpose()
    else
        WevOther()

// Ctrl+Z geri al, Ctrl+Shift+Z ileri al: yalniz Control ve Shift bitleri sinanir (Lock/Mod2 vb. yok sayilir).
// XLookupKeysym indeks 0 Shift basili iken de XK_z verir.
fn key_name_of(ks: ulint, state: uint):<> KeyName =
    if ks = XK_Escape then
        KeyEscape()
    else if ks = XK_space then
        KeySpace()
    else if ks = XK_z && g0uint_land_uint(state, ControlMask) != 0U then (
        if g0uint_land_uint(state, ShiftMask) != 0U then
            KeyRedo()
        else
            KeyUndo()
    ) else
        KeyOtherName()

// Yazilan karakter: rakam ve a-f ASCII kodu olarak, BackSpace 8, Return/KP_Enter 13; baska tus 0.
// Rakam/harf kolunda aralik karsilastirmadan tipe gecer (indeksli ulint; `*` iki karsilastirmanin olgusunu da tasir,
// `&&` tasimaz; ikisi de yan etkisiz): donusum kesin (sys/narrow.hats).
fn char_of_keysym(ks0: ulint):<> int = let
    val ks = airlock_ulint(ks0)
in
    if (ks >= 0x30UL) * (ks <= 0x39UL) then
        ulint2int_exact(ks)
    else if (ks >= 0x61UL) * (ks <= 0x66UL) then
        ulint2int_exact(ks)
    else if ks = 0xff08UL then
        8
    else if (ks = 0xff0dUL) || (ks = 0xff8dUL) then
        13
    else
        0
end

// Hareketteki basili tus (oncelik: orta > sag > sol).
fn held_button_of_mask(mask: uint):<> HeldButton =
    if g0uint_land_uint(mask, Button2Mask) != 0U then
        HeldMiddle()
    else if g0uint_land_uint(mask, Button3Mask) != 0U then
        HeldRight()
    else if g0uint_land_uint(mask, Button1Mask) != 0U then
        HeldLeft()
    else
        HeldNone()

fn client_msg_of(atom: ulint, wm: ulint):<> ClientMsg =
    if atom = wm then
        ClientClose()
    else
        ClientOtherMsg()

// Pencere boyutu ve imlec konumu (X'ten gelen C int'leri) burada BIR kez aralik tiplerine ayristirilir
// (sys/bounded_int.hats screen_extent_try / screen_pos_try). Aralik disi deger sessizce kirpilmaz: olay WevOutOfRange
// olur, saf adim onu uygulamaz ve FollowRejectInput ile tek satir loglanir (window/step_pure.sats WinInput).
fn decode_size(rw: int, rh: int, r: &WinInput):<!wrt> void = let
    val @(okw, w) = screen_extent_try(rw)
    val @(okh, h) = screen_extent_try(rh)
in
    if okw && okh then
        (r.w := w; r.h := h)
    else
        r.kind := WevOutOfRange()
end

fn decode_pos(rx: int, ry: int, r: &WinInput):<!wrt> void = let
    val @(okx, x) = screen_pos_try(rx)
    val @(oky, y) = screen_pos_try(ry)
in
    if okx && oky then
        (r.x := x; r.y := y)
    else
        r.kind := WevOutOfRange()
end

// ClientMessage data.l[0] (long) X protokolu atomunu (CARD32) tasir: [0, 2^32 - 1] disi deger (dis veri) olay
// WevOutOfRange olur (decode_size ile ayni politika); icindeyse unsigned long olarak karsilastirilir.
fn decode_client(ev: &XEvent, wm: ulint, r: &WinInput):<!wrt> void = let
    val @(ok, atom) = atom_try(ev.xclient.data.l.[0])
in
    if ok then
        r.client := client_msg_of(atom, wm)
    else
        r.kind := WevOutOfRange()
end

// X buton numarasi (1..5 ve ustu) kucuk bir isaretsiz sayidir (CARD8); saf adim int olarak ayristirir (input.dats).
// INT_MAX ustu (dis veri) olay WevOutOfRange olur.
fn decode_button(ev: &XEvent, r: &WinInput):<!wrt> void = let
    val @(ok, b) = uint_int_try(ev.xbutton.button)
in
    if ok then
        r.button := mouse_btn_of_code(b)
    else
        r.kind := WevOutOfRange()
end

// X sunucu zamani (Time = CARD32 milisaniye, ulint icinde): CARD32 tipte -> double saniye (kesin); tek yerde.
fn x_time_seconds{k:nat | k <= CARD32_MAX}(t: ulint(k)):<> double = dlit_div(card32_to_double(t), FL_1000())

// CARD32 disi zaman (dis veri) olay WevOutOfRange olur.
fn decode_etime(t: ulint, r: &WinInput):<!wrt> void = let
    val @(ok, k) = card32_try(t)
in
    if ok then
        r.etime := @{esec = x_time_seconds(k)}
    else
        r.kind := WevOutOfRange()
end

// Her tur yalniz kendi alanlarini okur (diger alanlar win_input_blank varsayilanidir).
fn decode_xevent(ev: &XEvent, wm: ulint, now: ClockSec):<!exn,!ref,!wrt> WinInput = let
    val k = xev_kind_of(ev.type)
    var r: WinInput = win_input_blank(k, now)
    val () =
        case+ k of
        | WevConfigure() => decode_size(ev.xconfigure.width, ev.xconfigure.height, r)
        | WevClient() => decode_client(ev, wm, r)
        | WevKeyPress() =>
            (
                r.key := key_name_of(XLookupKeysym(ev.xkey, 0), ev.xkey.state);
                r.ch := char_of_keysym(XLookupKeysym(ev.xkey, 0));
                r.key_time := ev.xkey.time
            )
        | WevKeyRelease() =>
            (
                r.key := key_name_of(XLookupKeysym(ev.xkey, 0), ev.xkey.state);
                r.key_time := ev.xkey.time
            )
        | WevPen() => ()
        | WevButtonPress() =>
            (
                decode_button(ev, r);
                decode_etime(ev.xbutton.time, r);
                decode_pos(ev.xbutton.x, ev.xbutton.y, r)
            )
        | WevButtonRelease() =>
            (
                decode_button(ev, r);
                decode_etime(ev.xbutton.time, r);
                decode_pos(ev.xbutton.x, ev.xbutton.y, r)
            )
        | WevMotion() =>
            (
                r.held := held_button_of_mask(ev.xmotion.state);
                decode_etime(ev.xmotion.time, r);
                decode_pos(ev.xmotion.x, ev.xmotion.y, r)
            )
        | WevOther() => ()
        | WevExpose() => ()
        | WevOutOfRange() => ()
        | WevFocusOut() => ()
in
    r
end

fn peek_absent():<> PeekInfo =
    @{present = false, is_press = false, key = KeyOtherName(), key_time = 0UL}

fn peek_other():<> PeekInfo =
    @{present = true, is_press = false, key = KeyOtherName(), key_time = 0UL}

// Bakilan olay: tus alanlari yalniz KeyPress ise okunur.
fn decode_peek(ev: &XEvent):<!exn,!ref,!wrt> PeekInfo =
    case+ xev_kind_of(ev.type) of
    | WevKeyPress() => @{
            present = true,
            is_press = true,
            key = key_name_of(XLookupKeysym(ev.xkey, 0), ev.xkey.state),
            key_time = ev.xkey.time
        }
    | WevConfigure() => peek_other()
    | WevClient() => peek_other()
    | WevKeyRelease() => peek_other()
    | WevPen() => peek_other()
    | WevButtonPress() => peek_other()
    | WevButtonRelease() => peek_other()
    | WevMotion() => peek_other()
    | WevOther() => peek_other()
    | WevExpose() => peek_other()
    | WevOutOfRange() => peek_other()
    | WevFocusOut() => peek_other()

// --- Odunc islemleri: kutu `@WIN_X11` ile acilir, tutamac `!Display` olarak verilir, kutu fold@ ile kapanir (kopya yok) ---
implement win_pending(xio, logio | c) = let
    val+ @WIN_X11(d, _, _, _) = c
    val n = XPending(xio | d)
    prval () = fold@(c)
in
    nat_try(n)
end

implement win_tick(c, now) = ()

// XNextEvent 0, XPeekEvent 1 dondurur (libX11 NextEvent.c, PeekEvent.c).
implement win_next(xio, logio | c, ev) = let
    val+ @WIN_X11(d, _, _, _) = c
    val r = XNextEvent(xio | d, ev)
    prval () = fold@(c)
in
    report_xlib_ret(
        logio | xlib_ret_zero(r),
        "{\"level\":\"warn\",\"event\":\"x_next_event\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )
end

implement win_decode(c, ev, now) = let
    val+ WIN_X11(_, id, _, _) = c
in
    decode_xevent(ev, id.wm_delete, now)
end

// Kuyrukta olay yoksa bakilmaz (XPeekEvent bloklardi).
implement win_peek(xio, logio | c, ev) = let
    val+ @WIN_X11(d, _, _, _) = c
    val p = (
        if ret_pos(XEventsQueued(xio | d, QueuedAfterReading)) then let
            val () = report_xlib_ret(
                logio | xlib_ret_one(XPeekEvent(xio | d, ev)),
                "{\"level\":\"warn\",\"event\":\"x_peek_event\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
            )
        in
            decode_peek(ev)
        end else
            peek_absent()
    ): PeekInfo
    prval () = fold@(c)
in
    p
end

implement win_pen_sample(xio, logio | c, ev, now, inp) = let
    val+ @WIN_X11(d, _, _, xs) = c
    val () = xi2_handle_raw_event(xio, logio | d, ev, now, xs, inp)
    prval () = fold@(c)
in
    ()
end
