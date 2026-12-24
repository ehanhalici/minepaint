// src/win_win32/win32_events.dats
// Win32 arka ucunun olay yarisi (yuz: win/win.sats). Ileti alinir, gereken degerler okunur, saf adim cagrilir
// (win_win32/w32_pure.sats); burada karar yoktur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/ret.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "win/win.sats"
staload "win_win32/hwnd.sats"
staload "win_win32/msg_pure.sats"
staload "win_win32/w32_pure.sats"
staload "win_win32/win32.sats"
staload "win_win32/conn_state.sats"
staload "win_state.sats"

#define PUMP_MAX 4096        // bir cagrida okunan en cok ileti (window/ karede en cok bu kadar olay bosaltir)

// --- Pencereye bakis ---
fn window_look(cio: !CONN_IO | h: HwndTry):<!exn,!ref,!wrt> Look = let
    var r: Rect
    val () = r.left := 0
    val () = r.top := 0
    val () = r.right := 0
    val () = r.bottom := 0
    val () = drop_int(GetClientRect(cio | h, r))
in
    @{w = r.right, h = r.bottom, focus = hwnd_is(h, GetFocus(cio | )), capture = hwnd_is(h, GetCapture(cio | ))}
end

fn client_origin(cio: !CONN_IO | h: HwndTry):<!exn,!ref,!wrt> Origin = let
    var p: Point
    val () = p.x := 0
    val () = p.y := 0
    val () = drop_int(ClientToScreen(cio | h, p))
in
    @{ox = p.x, oy = p.y}
end

fn key_mods(cio: !CONN_IO | ):<!exn,!ref,!wrt> Mods =
    @{
        lctrl = key_is_down(GetKeyState(cio | VKEY_LCONTROL)), rctrl = key_is_down(GetKeyState(cio | VKEY_RCONTROL)),
        ralt = key_is_down(GetKeyState(cio | VKEY_RMENU)), shift = key_is_down(GetKeyState(cio | VKEY_SHIFT))
    }

fn words_of(m: &Msg):<> Words =
    @{wl = wparam_lo(m.wParam), wh = wparam_hi(m.wParam), ll = lparam_lo(m.lParam), lh = lparam_hi(m.lParam)}

// --- Iletiler ---
// Bu bolumdeki islevlerin tipi yeri tasir: cagiran, kuyrukta iletinin en cok yazacagi kadar yer oldugunu kanitlar.
#define ROOM_HANDLE 595      // ROOM_MSG - ROOM_LOOK

fn capture_apply(cio: !CONN_IO | h: HwndTry, a: CapAct):<!exn,!ref,!wrt> void =
    case+ a of
    | CapKeep() => ()
    | CapTake() => let
            val () = drop_ptr(SetCapture(cio | h))
        in
        end
    | CapDrop() => let
            val () = drop_int(ReleaseCapture(cio | ))
        in
        end

fn msg_dispatch(cio: !CONN_IO | m: &Msg):<!exn,!ref,!wrt> void = let
    val () = drop_llint(DispatchMessageW(cio | m))
in
end

fn msg_note{h:nat}{n:qix | h <= n; n + ROOM_LIFT <= EVQ_CAP}(cio: !CONN_IO | win: HwndTry, r: &W32Rec(h, n) >> W32Rec(h, n2), m: &Msg):<!exn,!ref,!wrt>
    #[n2:int | n <= n2; n2 <= n + ROOM_LIFT] void = let
    val w = words_of(m)
    val timer = note_is_timer(m.message)
    val () = w32_note(r, note_of(m.message, w), w, timer)
in
    if timer then let
        val () = drop_int(KillTimer(cio | win, m.wParam))
    in
    end else
        ()
end

// --- Kalem ---
fn sample_of(p: &PenInfo):<> PenIn =
    @{
        x = p.pointerInfo.ptPixelLocation.x, y = p.pointerInfo.ptPixelLocation.y, flags = p.pointerInfo.pointerFlags,
        pen = p.penFlags, mask = p.penMask, pressure = p.pressure, time = p.pointerInfo.dwTime
    }

fn hist_sample{k:nat | k < PEN_HIST}(a: !arrayptr(PenInfo, PEN_HIST), k: int(k)):<!wrt> PenIn = let
    var p: PenInfo = a[k]
in
    sample_of(p)
end

// Gecmis en yeniden eskiye dizilidir: sondan basa yazilir, zaman sirasi korunur.
fun replay{h:nat}{n:qix | h <= n}{k:nat | k <= PEN_HIST; n + ROOM_PEN * k <= EVQ_CAP} .<k>. (
    r: &W32Rec(h, n) >> W32Rec(h, n2), a: !arrayptr(PenInfo, PEN_HIST), k: int(k), o: Origin
):<!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_PEN * k] void =
    if k > 0 then let
        val s = hist_sample(a, k - 1)
        val () = w32_pen(r, s, o)
    in
        replay(r, a, k - 1, o)
    end else
        ()

// Windows'un tek iletide birlestirdigi ornekler; okunamazsa iletinin kendi ornegi.
fn pen_history{h:nat}{n:qix | h <= n; n + ROOM_PEN * PEN_HIST <= EVQ_CAP}(
    cio: !CONN_IO | r: &Conn(h, n) >> Conn(h, n2), id: Word16, o: Origin
):<!exn,!ref,!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_PEN * PEN_HIST] void = let
    var count: uint = g1int2uint_int_uint(PEN_HIST)
    val p = ptrcast(r.hist)
    prval pf = arrayptr_takeout(r.hist)
    val ok = GetPointerPenInfoHistory(cio | g1int2uint_int_uint(id), count, !p)
    prval () = arrayptr_addback(pf | r.hist)
in
    if ret_nonzero(ok) then replay(r.st, r.hist, hist_count(count), o) else w32_pen(r.st, sample_of(r.one), o)
end

fn pen_sample{h:nat}{n:qix | h <= n; n + ROOM_PEN * PEN_HIST <= EVQ_CAP}(
    cio: !CONN_IO | win: HwndTry, r: &Conn(h, n) >> Conn(h, n2), id: Word16, m: &Msg
):<!exn,!ref,!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_PEN * PEN_HIST] void = let
    val o = client_origin(cio | win)
in
    if ret_nonzero(GetPointerPenInfo(cio | g1int2uint_int_uint(id), r.one)) then (
        if has_history(r.one.pointerInfo.historyCount) then pen_history(cio | r, id, o) else w32_pen(r.st, sample_of(r.one), o)
    ) else
        w32_pen(r.st, pen_of_words(words_of(m), m.time), o)
end

fn is_pen(cio: !CONN_IO | id: Word16):<!exn,!ref,!wrt> bool = let
    var kind: ulint = 0UL
    val ret = GetPointerType(cio | g1int2uint_int_uint(id), kind)
in
    is_pen_type(ret, kind)
end

// Dokunma Windows'un fare iletilerine cevirmesi icin dagitilir; kalem burada tuketilir (fareye cevrilmez, cift olay olmaz).
fn msg_pointer{h:nat}{n:qix | h <= n; n + ROOM_HANDLE <= EVQ_CAP}(cio: !CONN_IO | win: HwndTry, r: &Conn(h, n) >> Conn(h, n2), m: &Msg):<!exn,!ref,!wrt>
    #[n2:int | n <= n2; n2 <= n + ROOM_HANDLE] void = let
    val id = wparam_lo(m.wParam)
in
    if pen_is_ours(r.st, is_pen(cio | id), id) then let
        val () = w32_pen_enter(r.st, id)
    in
        pen_sample(cio | win, r, id, m)
    end else
        msg_dispatch(cio | m)
end

fn msg_key{h:nat}{n:qix | h <= n; n + ROOM_KEY <= EVQ_CAP}(
    cio: !CONN_IO | r: &W32Rec(h, n) >> W32Rec(h, n2), down: bool, m: &Msg
):<!exn,!ref,!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_KEY] void = w32_key(r, down, words_of(m), key_mods(cio | ), word32(m.time))

fn msg_mouse{h:nat}{n:qix | h <= n; n + ROOM_MOUSE <= EVQ_CAP}(
    cio: !CONN_IO | win: HwndTry, r: &W32Rec(h, n) >> W32Rec(h, n2), k: MsgKind, m: &Msg
):<!exn,!ref,!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_MOUSE] void =
    capture_apply(cio | win, w32_mouse(r, k, msg_button(m.message), words_of(m), word32(m.time)))

fn msg_handle{h:nat}{n:qix | h <= n; n + ROOM_HANDLE <= EVQ_CAP}(cio: !CONN_IO | win: HwndTry, r: &Conn(h, n) >> Conn(h, n2), m: &Msg):<!exn,!ref,!wrt>
    #[n2:int | n <= n2; n2 <= n + ROOM_HANDLE] void = let
    val k = msg_kind(m.message)
in
    case+ k of
    | MkMove() => msg_mouse(cio | win, r.st, k, m)
    | MkPress() => msg_mouse(cio | win, r.st, k, m)
    | MkRelease() => msg_mouse(cio | win, r.st, k, m)
    | MkWheel() => w32_wheel(r.st, words_of(m), client_origin(cio | win), word32(m.time))
    | MkKeyDown() => msg_key(cio | r.st, true, m)
    | MkKeyUp() => msg_key(cio | r.st, false, m)
    | MkSysKeyDown() => let
            val () = msg_key(cio | r.st, true, m)
        in
            msg_dispatch(cio | m)
        end
    | MkSysKeyUp() => let
            val () = msg_key(cio | r.st, false, m)
        in
            msg_dispatch(cio | m)
        end
    | MkPointer() => msg_pointer(cio | win, r, m)
    | MkPaint() => let
            val () = drop_int(ValidateRect(cio | win, the_null_ptr))
        in
            w32_note(r.st, NoteExpose(), words_of(m), false)
        end
    | MkNote() => msg_note(cio | win, r.st, m)
    | MkQuit() => w32_note(r.st, NoteClose(), words_of(m), false)
    | MkOther() => msg_dispatch(cio | m)
end

// WM_QUIT is parcacigina gelir (tutamaci yoktur); baska pencerelerin (giris yontemi) iletileri oldugu gibi dagitilir.
fn msg_route{h:nat}{n:qix | h <= n; n + ROOM_HANDLE <= EVQ_CAP}(cio: !CONN_IO | win: HwndTry, r: &Conn(h, n) >> Conn(h, n2), m: &Msg):<!exn,!ref,!wrt>
    #[n2:int | n <= n2; n2 <= n + ROOM_HANDLE] void =
    if msg_is_ours(m.message, hwnd_is(win, m.hwnd)) then msg_handle(cio | win, r, m) else msg_dispatch(cio | m)

// Yer varken ileti alinir. Bakis PeekMessageW'den SONRADIR: dogrudan gelen iletiler (boyut, odak, yakalama) onun icinde islenir.
fun msg_pump{h:nat}{n:qix | h <= n}{k:nat | k <= PUMP_MAX} .<k>. (cio: !CONN_IO | win: HwndTry, r: &Conn(h, n) >> Conn(h, n2), m: &Msg, k: int(k)):<!exn,!ref,!wrt>
    #[n2:qix | n <= n2] void =
    if k > 0 then (
        if rec_room(r.st) then let
            val got = PeekMessageW(cio | m, the_null_ptr, 0u, 0u, REMOVE_MSG)
            val () = w32_look(r.st, window_look(cio | win))
        in
            if ret_nonzero(got) then let
                val () = msg_route(cio | win, r, m)
            in
                msg_pump(cio | win, r, m, pump_left(k, m.message, words_of(m)))
            end else
                ()
        end else
            ()
    ) else
        ()

implement win_pending(cio, logio | c) = let
    val+ @W32_CONN(id, r) = c
    var m: Msg
    val () = m.hwnd := the_null_ptr
    val () = m.message := 0u
    val () = m.wParam := 0ull
    val () = m.lParam := 0LL
    val () = m.time := 0u
    val () = msg_pump(cio | id.hwnd, r, m, PUMP_MAX)
    val n = rec_count(r.st)
    prval () = fold@(c)
in
    @(true, n)
end

// Otomatik tekrari Windows uretir. Boyut ve odak win_pending'de her iletiden sonra okunur; burada Win32 kaniti yoktur.
implement win_tick(c, now) = ()

implement win_next(cio, logio | c, ev) = let
    val+ @W32_CONN(_, r) = c
    val () = rec_pop(r.st)
    val () = ev := 0
    prval () = fold@(c)
in
end

fn current(c: !WinConn):<> W32Ev = let
    val+ @W32_CONN(_, r) = c
    val e = rec_cur(r.st)
    prval () = fold@(c)
in
    e
end

implement win_decode(c, ev, now) = w32_ev_input(current(c), now)

implement win_pen_sample(cio, logio | c, ev, now, inp) = let
    val e = current(c)
    val p = w32_pen_pressure(e.pen, e.touch)
in
    case+ e.tip of
    | TipNib() => input_set_stylus_pressure(p, now, inp)
    | TipEraser() => input_set_eraser_pressure(p, now, inp)
end

implement win_peek(cio, logio | c, ev) = let
    val+ @W32_CONN(_, r) = c
    val p = rec_peek(r.st)
    prval () = fold@(c)
in
    p
end
