// src/window/events.dats
// Olay dongusunun YORUMLAYICISI (kabuk, G21/G22): X_IO / CLOCK_IO / LOG_IO / FS_IO / GFX_IO kanitlarini bu modulde
// yalniz bu dosya ve pencere yasam dongusu (window.dats) tutar. Bir kare: bekleyen olay sayisi okunur, her olay ham
// XEvent'ten bir kez cozulur (XInput) ve saf adima (window/step_pure.sats) tipli yanit olarak verilir; saf adimin
// dondurdugu duz plan (canvas GL eylemi, XI2 isleme, bosluk otomatik tekrari bakisi, cizim duzeni, uyku, log)
// burada yerine getirilir. Karar ve aritmetik burada YOKTUR (M008: kanit tutan fonksiyon govdesinde hesap yok).
//
// Sonlanma (G11): bu dosyada sonlanmayan TEK fonksiyon `app_drive`'dir (asagida). Bir kare `app_step` toplam bir
// adimdir: olay bosaltma ozyinelemesi kare basindaki sayi ile sinirlidir (olcu n - i). Kareleri kullanici cikana kadar
// tekrarlayan tek sinirsiz fonksiyon `app_drive`'dir (burada, ATS; NONTERM_ALLOWED'de adiyla izinli). Surucu
// hicbir sey sahiplenmez: dunya kutusu (World) burada kurulur, surucuye `!World` olarak odunc verilir ve surucu
// dondukten sonra burada bozulur (kaynaklar birakilir, oturum kaydedilir).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/fs_io.sats"
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "sys/clock_io.sats"
staload "sys/time_units.sats"
staload "sys/nzfloat.sats"
staload "sys/log_io.sats"
staload "sys/buf.sats"
staload "window/window.sats"
staload "x11/xlib_copy.sats"

staload "x11/event.sats"
staload "window/app_box.sats"
staload "x11/x_io.sats"
staload "window/input.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "effect/need.sats"
staload "window/effects.sats"
staload "window/step_pure.sats"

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

// --- Cozme: ham XEvent alanlari -> XInput (kanitsiz salt okurlar; X sabitleri yalniz burada) ---
// X olay turu sinirda BIR kez tipli ture cozulur.
fn xev_kind_of(t: int):<> XevKind =
    if t = ConfigureNotify then
        XevConfigure()
    else if t = ClientMessage then
        XevClient()
    else if t = KeyPress then
        XevKeyPress()
    else if t = KeyRelease then
        XevKeyRelease()
    else if t = GenericEvent then
        XevGeneric()
    else if t = ButtonPress then
        XevButtonPress()
    else if t = ButtonRelease then
        XevButtonRelease()
    else if t = MotionNotify then
        XevMotion()
    else if t = FocusOut then
        XevFocusOut()
    else if t = Expose then
        XevExpose()
    else
        XevOther()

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
        ClientWmDelete()
    else
        ClientOtherMsg()

// Pencere boyutu ve imlec konumu (X'ten gelen C int'leri) burada BIR kez aralik tiplerine ayristirilir
// (sys/bounded_int.hats screen_extent_try / screen_pos_try). Aralik disi deger sessizce kirpilmaz: olay XevOutOfRange
// olur, saf adim onu uygulamaz ve FollowRejectInput ile tek satir loglanir (window/step_pure.sats XInput).
fn decode_size(rw: int, rh: int, r: &XInput):<!wrt> void = let
    val @(okw, w) = screen_extent_try(rw)
    val @(okh, h) = screen_extent_try(rh)
in
    if okw && okh then
        (r.w := w; r.h := h)
    else
        r.kind := XevOutOfRange()
end

fn decode_pos(rx: int, ry: int, r: &XInput):<!wrt> void = let
    val @(okx, x) = screen_pos_try(rx)
    val @(oky, y) = screen_pos_try(ry)
in
    if okx && oky then
        (r.x := x; r.y := y)
    else
        r.kind := XevOutOfRange()
end

// ClientMessage data.l[0] (long) X protokolu atomunu (CARD32) tasir: [0, 2^32 - 1] disi deger (dis veri) olay
// XevOutOfRange olur (decode_size ile ayni politika); icindeyse unsigned long olarak karsilastirilir.
fn decode_client(ev: &XEvent, wm: ulint, r: &XInput):<!wrt> void = let
    val @(ok, atom) = atom_try(ev.xclient.data.l.[0])
in
    if ok then
        r.client := client_msg_of(atom, wm)
    else
        r.kind := XevOutOfRange()
end

// X buton numarasi (1..5 ve ustu) kucuk bir isaretsiz sayidir (CARD8); saf adim int olarak ayristirir (input.dats).
// INT_MAX ustu (dis veri) olay XevOutOfRange olur.
fn decode_button(ev: &XEvent, r: &XInput):<!wrt> void = let
    val @(ok, b) = uint_int_try(ev.xbutton.button)
in
    if ok then
        r.button := b
    else
        r.kind := XevOutOfRange()
end

// X sunucu zamani (Time = CARD32 milisaniye, ulint icinde): CARD32 tipte -> double saniye (kesin); tek yerde.
fn x_time_seconds{k:nat | k <= CARD32_MAX}(t: ulint(k)):<> double = dlit_div(card32_to_double(t), FL_1000())

// CARD32 disi zaman (dis veri) olay XevOutOfRange olur.
fn decode_xtime(t: ulint, r: &XInput):<!wrt> void = let
    val @(ok, k) = card32_try(t)
in
    if ok then
        r.xtime := @{xsec = x_time_seconds(k)}
    else
        r.kind := XevOutOfRange()
end

// Her tur yalniz kendi alanlarini okur (diger alanlar xinput_blank varsayilanidir).
fn decode_xevent(ev: &XEvent, wm: ulint, now: ClockSec):<!exn,!ref,!wrt> XInput = let
    val k = xev_kind_of(ev.type)
    var r: XInput = xinput_blank(k, now)
    val () =
        case+ k of
        | XevConfigure() => decode_size(ev.xconfigure.width, ev.xconfigure.height, r)
        | XevClient() => decode_client(ev, wm, r)
        | XevKeyPress() =>
            (
                r.key := key_name_of(XLookupKeysym(ev.xkey, 0), ev.xkey.state);
                r.ch := char_of_keysym(XLookupKeysym(ev.xkey, 0));
                r.key_time := ev.xkey.time
            )
        | XevKeyRelease() =>
            (
                r.key := key_name_of(XLookupKeysym(ev.xkey, 0), ev.xkey.state);
                r.key_time := ev.xkey.time
            )
        | XevGeneric() => ()
        | XevButtonPress() =>
            (
                decode_button(ev, r);
                decode_xtime(ev.xbutton.time, r);
                decode_pos(ev.xbutton.x, ev.xbutton.y, r)
            )
        | XevButtonRelease() =>
            (
                decode_button(ev, r);
                decode_xtime(ev.xbutton.time, r);
                decode_pos(ev.xbutton.x, ev.xbutton.y, r)
            )
        | XevMotion() =>
            (
                r.held := held_button_of_mask(ev.xmotion.state);
                decode_xtime(ev.xmotion.time, r);
                decode_pos(ev.xmotion.x, ev.xmotion.y, r)
            )
        | XevOther() => ()
        | XevExpose() => ()
        | XevOutOfRange() => ()
        | XevFocusOut() => ()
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
    | XevKeyPress() => @{
            present = true,
            is_press = true,
            key = key_name_of(XLookupKeysym(ev.xkey, 0), ev.xkey.state),
            key_time = ev.xkey.time
        }
    | XevConfigure() => peek_other()
    | XevClient() => peek_other()
    | XevKeyRelease() => peek_other()
    | XevGeneric() => peek_other()
    | XevButtonPress() => peek_other()
    | XevButtonRelease() => peek_other()
    | XevMotion() => peek_other()
    | XevOther() => peek_other()
    | XevExpose() => peek_other()
    | XevOutOfRange() => peek_other()
    | XevFocusOut() => peek_other()

// --- Yanit ureticiler (her biri kendi etki kanitiyla; yanitin tur indeksi isteginkiyle aynidir) ---
fn perform_pending(xio: !X_IO | app: !MpApp):<!exn,!ref,!wrt> Reply(nk_pending, PendingCount) =
    @{kind = 3, body = app_pending(xio | app)}

// Saat okunamazsa (clock_gettime hata dondurdu: pratikte hic) tipli ret: tek satir loglanir, zaman 0.0 olur.
fn read_clock(logio: !LOG_IO, clk: !CLOCK_IO |):<!exn,!ref,!wrt> ClockSec = let
    val @(ok, t) = get_time_seconds(clk | )
in
    if ok then
        @{clk = t}
    else let
        val () = log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"clock_read\",\"status\":\"rejected\",\"reason\":\"clock_gettime_failed\",\"fallback\":\"time_zero\"}"
        )
    in
        @{clk = 0.0}
    end
end

fn perform_clock(logio: !LOG_IO, clk: !CLOCK_IO |):<!exn,!ref,!wrt> Reply(nk_clock, ClockSec) =
    @{kind = 6, body = read_clock(logio, clk |)}

// Bilgi tasimayan Xlib donusu (x11/x_io.sats XlibRet): beklenmeyen deger tek satir; normal kosuda hic yazilmaz.
fn report_xlib_ret(logio: !LOG_IO | f: XlibRet, line: string):<!exn,!ref,!wrt> void =
    case+ f of
    | XlibRetExpected() => ()
    | XlibRetUnexpected() => log_error(logio | line)

fn next_event(
    xio: !X_IO, logio: !LOG_IO | app: !MpApp,
    ev: &XEvent? >> XEvent
):<!exn,!ref,!wrt> void =
    report_xlib_ret(
        logio | app_next_event(xio | app, ev),
        "{\"level\":\"warn\",\"event\":\"x_next_event\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
    )

fn perform_read(
    xio: !X_IO, clk: !CLOCK_IO, logio: !LOG_IO | app: !MpApp,
    ev: &XEvent? >> XEvent
):<!exn,!ref,!wrt> Reply(nk_xevent, XInput) = let
    val () = next_event(xio, logio | app, ev)
    val now = read_clock(logio, clk |)
in
    @{kind = 4, body = decode_xevent(ev, app_wm_delete(app), now)}
end

// Kuyrukta olay yoksa bakilmaz (XPeekEvent bloklardi).
fn perform_peek(
    xio: !X_IO, logio: !LOG_IO | app: !MpApp,
    nev: &XEvent? >> XEvent?
):<!exn,!ref,!wrt> Reply(nk_peek, PeekInfo) =
    if app_has_queued(xio | app, QueuedAfterReading) then let
        val () = report_xlib_ret(
            logio | app_peek_event(xio | app, nev),
            "{\"level\":\"warn\",\"event\":\"x_peek_event\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
        )
    in
        @{kind = 5, body = decode_peek(nev)}
    end else
        @{kind = 5, body = peek_absent()}

// --- Dunya kutusu: dongu boyunca yasayan her sey (tek tahsis; olay basina tahsis yok) ---
// ev: olay degeri (XEvent, kutunun icinde); peek: bakis/tuketme degeri (bosluk otomatik tekrari); ikisi de dongu
// basinda tanimsizdir (XEvent?) ve yalniz XNextEvent/XPeekEvent'in yazdigi karede okunur; model: saf adimin durumu; policy: oturum
// yuklemesinden gelen kaydetme karari. Kanitlar (GL/X pencereyle dogar, LOG/CLOCK/FS ortamdan devredilir) kutuyla
// birlikte tasinir ve kutu bozulunca geri alinir.
// ca/canvas: canvas arenasi ve tutamaci ayni statik indeksi tasir (tutamac c < n, CanvasIn(n)): cv_* cagrilari
// tutamaci yeniden denetlemez.
vtypedef WorldRec(n:int,nb:int) = @{
    app = MpApp,
    ev = XEvent?,
    peek = XEvent?,
    inp = InputState,
    ca = CanvasArena(n, nb),
    canvas = CanvasIn(n),
    ui = UiState,
    gfx = Gfx,
    model = AppModel,
    policy = SavePolicy
}

datavtype World(int,int) =
    {n,nb:nat} WORLD(n, nb) of (GFX_IO, X_IO, LOG_IO, CLOCK_IO, FS_IO, MEM_IO | WorldRec(n, nb))

// --- Planlarin yerine getirilmesi ---
fn perform_canvas{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    c: CanvasCmd,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    case+ c.act of
    | CanvasIdle() => ()
    | CanvasDown() => cv_on_mouse_down(mio, gio | canvas, c.x, c.y, c.gesture, c.pressure, c.now.xsec, ca, gfx)
    | CanvasMove() => cv_on_mouse_move(mio, gio | canvas, c.x, c.y, c.gesture, c.pressure, c.now.xsec, ca, gfx)
    | CanvasUp() => cv_on_mouse_up(mio, gio | canvas, c.x, c.y, c.gesture, c.now.xsec, ca, gfx)
    | CanvasUndo() => cv_undo(gio | canvas, ca, gfx)
    | CanvasRedo() => cv_redo(gio | canvas, ca, gfx)
    | CanvasTick() => cv_stroke_tick(mio, gio | canvas, c.now.xsec, ca, gfx)

fn perform_peek_space(
    xio: !X_IO, logio: !LOG_IO | app: !MpApp,
    model: &AppModel,
    peek: &XEvent? >> XEvent?,
    release_time: ulint
):<!exn,!ref,!wrt> PeekOutcome = let
    val o = app_on_peek(model, release_time, perform_peek(xio, logio | app, peek))
    val () =
        case+ o of
        | PeekConsume() => next_event(xio, logio | app, peek)
        | PeekKeep() => ()
in
    o
end

// ev: bu karede okunmus olay (XI2 cerezi buradan islenir); peek: bosluk tekrarinin bakis degeri. Donus: kuyruktan bir
// olay daha tuketildi mi (PeekConsume; bosaltma sayacina eklenir, S10).
fn perform_follow(
    gio: !GFX_IO, xio: !X_IO, logio: !LOG_IO | app: !MpApp,
    ev: &XEvent,
    peek: &XEvent? >> XEvent?,
    model: &AppModel,
    inp: !InputState,
    gfx: !Gfx,
    p: EventPlan
):<!exn,!ref,!wrt> PeekOutcome =
    case+ p.follow of
    | FollowNone() => PeekKeep()
    | FollowXi2() => (app_process_raw(xio, logio | app, ev, p.now, inp); PeekKeep())
    | FollowPeekSpace() => perform_peek_space(xio, logio | app, model, peek, p.key_time)
    | FollowExpose() => (gfx_expose(gio | gfx); PeekKeep())
    | FollowRejectInput() => (log_error(logio | event_reject_line()); PeekKeep())

fn handle_event{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | r: &WorldRec(n, nb)
):<!exn,!ref,!wrt> PeekOutcome = let
    val p = app_on_event(
        r.model,
        perform_read(xio, clk, logio | r.app, r.ev),
        r.canvas,
        r.ca,
        r.inp,
        r.ui
    )
    val () = perform_canvas(mio, gio | r.canvas, r.ca, p.canvas, r.gfx)
    // Pan ya da tekerlek kamerayi degistirdiyse: gidilen yere bellek ayrilir ya da kamera geri doner.
    val () = cv_settle_camera(mio, gio | r.canvas, r.ca, r.gfx)
in
    perform_follow(gio, xio, logio | r.app, r.ev, r.peek, r.model, r.inp, r.gfx, p)
end

// Kare basinda belirlenen sayida olay (DrainPlan: en cok MAX_EVENTS_PER_FRAME; kalan X kuyrugunda sonraki kareye
// kalir). Olcu k - i, yakitsiz. Bosluk otomatik tekrari ciftinin tuketilen yarisi da sayilir (S10, app_drain_next):
// sayilmasaydi karenin son XNextEvent'i bos kuyrukta bloklar, bosluk basili tutulurken kare sonraki otomatik tekrari
// (~33 ms) beklerdi.
fun drain{n,nb:int}{k:nat | k <= MAX_EVENTS_PER_FRAME}{i:nat | i <= k} .<k-i>. (
    mio: !MEM_IO, gio: !GFX_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | i: int(i),
    k: int(k),
    r: &WorldRec(n, nb)
):<!exn,!ref,!wrt> void =
    if i < k then let
        val o = handle_event(mio, gio, clk, xio, logio | r)
    in
        drain(mio, gio, clk, xio, logio | app_drain_next(i, k, o), k, r)
    end else
        ()

fn report_drain(logio: !LOG_IO | v: PendingVerdict):<!exn,!ref,!wrt> void =
    case+ v of
    | PendingRejected() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"x_pending\",\"status\":\"rejected\",\"reason\":\"negative_count\",\"fallback\":\"skip_drain\"}"
        )
    | PendingAccepted() => ()

// Kare sonu uykusu sinyalle erken bittiyse (EINTR) kare kisa kalir: tek satir (kare basina en cok bir).
fn report_sleep(logio: !LOG_IO | f: SleepFate):<!exn,!ref,!wrt> void =
    case+ f of
    | SleepFull() => ()
    | SleepInterrupted() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"frame_sleep\",\"status\":\"rejected\",\"reason\":\"interrupted\",\"fallback\":\"short_frame\"}"
        )

fn render_overlay(gio: !GFX_IO | p: FramePlan, u: &UiState, gfx: !Gfx):<!exn,!ref,!wrt> void =
    case+ p.mode of
    | RenderWithSidebar() => (
            widgets_render_dock(gio | p.dock, u, gfx);
            widgets_render_gear(gio | p.gear_x, u, gfx)
        )
    | RenderFloatingToggle() => widgets_render_floating_toggle(gio | p.win_wf, p.now.clk, u, gfx)

// Cizim: canvas, ekran izdusumu, kenar cubugu ya da yuzen dugme, takas.
fn present{n,nb:int}(gio: !GFX_IO, xio: !X_IO | r: &WorldRec(n, nb), p: FramePlan):<!exn,!ref,!wrt> void = let
    val bg = widgets_bg_color(r.ui)
    val () = cv_render_at(gio | r.canvas, p.canvas_x, p.canvas_w, p.canvas_h, bg.r, bg.g, bg.b, r.ca, r.gfx)
    val () = gfx_ui_begin(
        gio | @{w = p.win_w, h = p.win_h, ortho_w = p.ortho_w, ortho_h = p.ortho_h, scale = p.ui_scale}, r.gfx
    )
    val () = render_overlay(gio | p, r.ui, r.gfx)
    val () =
        if widgets_settings_open(r.ui) then
            widgets_render_settings(gio | p.ui_w, p.ui_h, r.ui, r.gfx)
        else
            ()
in
    app_present(gio, xio | r.app, r.gfx)
end

fn report_reject(logio: !LOG_IO | rj: FrameRejects, k: RejectKind):<!exn,!ref,!wrt> void =
    if frame_reject_due(rj, k) then
        log_error(logio | frame_reject_line(k))
    else
        ()

// Kare retleri (canvas ve ui verisi) kare cizildikten sonra okunur; her tur en cok bir satir yazar, sira saf adimin
// frame_reject_kind_at sirasidir. Olcu FRAME_REJECT_KINDS - k.
fun report_frame_rejects{k:nat | k <= FRAME_REJECT_KINDS} .<FRAME_REJECT_KINDS-k>. (
    logio: !LOG_IO | rj: FrameRejects,
    k: int(k)
):<!exn,!ref,!wrt> void =
    if k < FRAME_REJECT_KINDS then (
        report_reject(logio | rj, frame_reject_kind_at(k));
        report_frame_rejects(logio | rj, k + 1)
    ) else
        ()

// Kanitsiz okuyucular (okuma bayraklari temizler).
fn surface_is_short(f: SurfaceFate):<> bool =
    case+ f of
    | SurfaceReady() => false
    | SurfaceShort() => true
    | SurfaceStillShort() => false

fn take_frame_rejects{n,nb:int}(r: &WorldRec(n, nb), f: SurfaceFate):<!wrt> FrameRejects =
    @{
        canvas = cv_take_rejects(r.ca),
        canvas_input = cv_take_input_reject(r.ca),
        history_overflow = cv_take_history_overflow(r.ca),
        canvas_memory = cv_take_memory_short(r.ca),
        surface_memory = surface_is_short(f),
        ui = widgets_take_rejects(r.ui)
    }

// Tek kare: olaylari bosalt, ciz, retleri raporla, kare hizini sabitle. Toplam adim; donus devam/cik.
fn step_frame{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | r: &WorldRec(n, nb)
):<!exn,!ref,!wrt> bool = let
    val d = app_drain_plan(perform_pending(xio | r.app))
    val () = report_drain(logio | d.verdict)
    val () = drain(mio, gio, clk, xio, logio | 0, d.count, r)
    val fp = app_frame_plan(r.model, perform_clock(logio, clk |), r.ui)
    // Zaman surucusu: tutulan vurus hareketsiz karede bir tik alir (yumusatilmis firca imlece gercek zamanda yaklasir).
    val () = perform_canvas(mio, gio | r.canvas, r.ca, app_tick_plan(r.model, fp.now), r.gfx)
    // Bellek yalniz buraya kadar istenir: present MEM_IO almaz. Boyut degisince gorunumun ortasi da degisir.
    val () = cv_settle_camera(mio, gio | r.canvas, r.ca, r.gfx)
    val fate = gfx_resize(mio, gio | fp.win_w, fp.win_h, r.gfx)
    val () = present(gio, xio | r, fp)
    val () = report_frame_rejects(logio | take_frame_rejects(r, fate), 0)
    val () = report_sleep(logio | sleep_usec(clk | fp.sleep_usec))
in
    app_continues(r.model)
end

// Tek kare adimi (toplam): kutuyu odunc alir, bir kare isler, kutuyu geri verir; devam (true) ya da cik (false).
extern fun app_step{n,nb:int}(w: !World(n, nb)):<!exn,!ref,!wrt> bool

implement app_step(w) = let
    val+ @WORLD(gio, xio, logio, clk, fsio, mio | r) = w
    val more = step_frame(mio, gio, clk, xio, logio | r)
    prval () = fold@(w)
in
    more
end

// Uygulamanin TEK sonlanmayan fonksiyonu (scripts/check_rules.py NONTERM_ALLOWED: `src/window/events.dats:app_drive`):
// kare adimini kullanici cikis isteyene kadar tekrarlar. Etkisi `!ntm` icerir ve metrigi yoktur; ozyineleme kuyruk
// konumundadir, uretilen C bir `goto` dongusudur (scripts/check_tailcall.py T001 cagri cizgesinde cevrim gormez).
// Kutuyu okumaz, kopyalamaz, serbest birakmaz: `!World` odunc alir. Canlilik tiple degil duman testleriyle sinanir.
fun app_drive{n,nb:int}(w: !World(n, nb)):<!ntm,!exn,!ref,!wrt> void =
    if app_step(w) then app_drive(w) else ()

// HiDPI olcegi (acilista bir kez, oturumdan once): app_create'in pencereden once okudugu olcek (app_ui_scale; en kucuk
// boyut ipucu onunla zaten yazildi) arayuz durumuna yazilir. Ret (q = 4) tek satir loglanir (metin: window/step_pure.dats
// ui_scale_reject_line).
fn load_ui_scale{n,nb:int}(w: !World(n, nb)):<!exn,!ref,!wrt> void = let
    val+ @WORLD(gio, xio, logio, clk, fsio, mio | r) = w
    val v = app_ui_scale(r.app)
    val () = widgets_set_ui_scale(r.ui, v.q)
    val vd = v.verdict
    val () = if ui_scale_rejected(vd) then log_error(logio | ui_scale_reject_line(vd)) else ()
    prval () = fold@(w)
in
    ()
end

// Oturum yukleme: dunya kutusunun arayuz durumuna ve canvas'ina uygulanir; kaydetme politikasi kutuya yazilir.
fn load_session{n,nb:int}(w: !World(n, nb), sb: &SessionBufs):<!exn,!ref,!wrt> void = let
    val+ @WORLD(gio, xio, logio, clk, fsio, mio | r) = w
    val () = r.policy := session_load(fsio, logio | sb, r.canvas, r.ca, r.ui)
    prval () = fold@(w)
in
    ()
end

// Cikista kaydetme karari saf adimdadir (app_quit_save); bastirilan kayit oturumu bicimlemez ve dosyaya dokunmaz,
// neden tek satir olarak kaydedilir (effects.dats report_save_suppressed).
fn save_session(
    fsio: !FS_IO, logio: !LOG_IO | policy: SavePolicy,
    sb: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> void =
    case+ app_quit_save(policy) of
    | QuitWriteSession() => session_save(fsio, logio | sb, u)
    | QuitReportSuppressed() => report_save_suppressed(logio | policy)

// Baslangic tahsisleri -> oturum yukle -> surucu -> oturum kaydet -> birak. Cekirdek (ui) yalniz tipli duz yanitlar
// alir, kabuk effects.dats ile yerine getirir (G22). Yukleme sonucunun kaydetmeye etkisi tipli bir degerdir
// (SavePolicy; yukleme oncesi kutuda SaveAllowed durur ve yukleme onu yazar).
fn run_app{c,n,nb:nat | c < n}(
    gio: GFX_IO, xio: X_IO, logio: LOG_IO, clk: CLOCK_IO, fsio: FS_IO, mio: MEM_IO | app: MpApp,
    canvas_ptr: CanvasId(c),
    ca: CanvasArena(n, nb),
    u: UiState
):<!ntm,!exn,!ref,!wrt>(LOG_IO, CLOCK_IO, FS_IO, MEM_IO | WindowRun(n, nb)) = let
    var sb: SessionBufs = session_bufs_new()
    // Cizim ara katmaninin muhasebesi (GL: geri al havuzu da): yuzey acikken (app_create) olay dongusunden once BIR kez kurulur.
    val gfx = gfx_new()
    val () = gfx_init(gio | gfx)
    // Olay degerleri kutunun icinde, tanimsiz baslar (XEvent?): ilk okuma XNextEvent/XPeekEvent'tir.
    var ev0: XEvent?
    val w = WORLD{n,nb}(
        gio, xio, logio, clk, fsio, mio | @{
            app = app,
            ev = ev0,
            peek = ev0,
            inp = input_state_new(),
            ca = ca,
            canvas = canvas_ptr,
            ui = u,
            gfx = gfx,
            model = app_model_init(),
            policy = SaveAllowed()
        }
    )
    val () = load_ui_scale(w)
    val () = load_session(w, sb)
    val () = app_drive(w)
    val+ ~WORLD(gio1, xio1, logio1, clk1, fsio1, mio1 | r) = w
    var ui1: UiState = r.ui
    val () = save_session(fsio1, logio1 | r.policy, sb, ui1)
    val () = ui_state_free(ui1)
    val () = session_bufs_free(sb)
    val () = input_state_free(r.inp)
    val () = gfx_free(r.gfx)
    val () = app_destroy(logio1, gio1, xio1 | r.app)
in
    (logio1, clk1, fsio1, mio1 | @(0, r.ca))
end

// Ortam kanitlari (LOG/CLOCK/FS) ve canvas arenasi kabuktan (app/ui.dats) devralinir ve geri verilir; arayuz durumu
// burada birakilir. env_close ve arenanin serbest birakilmasi kabukta (G25: canli blok raporu tum sahipler birakildiktan sonra).
implement window_create_and_run(logio, clk, fsio, mio | canvas_ptr, ca, u) = let
    val (pfo | opt) = app_create(logio | 1000, 600, "MinePaint")
in
    case+ opt of
    | ~None_vt() => let
            prval None_v() = pfo
            val () = ui_state_free(u)
        in
            (logio, clk, fsio, mio | @(1, ca))
        end
    | ~Some_vt(app) => let
            prval Some_v(@(gio, xio)) = pfo
        in
            run_app(gio, xio, logio, clk, fsio, mio | app, canvas_ptr, ca, u)
        end
end
