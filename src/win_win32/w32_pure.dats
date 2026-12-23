// src/win_win32/w32_pure.dats
// SAF: Win32 olay durum makinesi (yuz: win_win32/w32_pure.sats): kurulus, kuyruk, pencereye bakis, fare, tekerlek, klavye.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "sys/screen_px.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "win_win32/msg_pure.sats"
staload "win_win32/w32_pure.sats"

// --- Kurulus ---
fn no_btns():<> BtnsDown = @{l = BtnFree(), m = BtnFree(), r = BtnFree()}

implement rec_new() =
    @{
        q = arrayptr_make_elt<W32Ev>(i2sz(EVQ_CAP), w32_plain_ev(WevOther())),
        qs = @(0, 0),
        cur = w32_plain_ev(WevOther()),
        size = @{w = 0, h = 0},
        size_bad = false,
        focus = false,
        mouse = @{x = 0, y = 0, seen = false, time = 0u, wheel = 0, down = no_btns()},
        pen = @{id = 0, x = 0, y = 0, seen = false, time = 0u, down = no_btns()}
    }

implement rec_free(r) = arrayptr_free(r.q)

// --- Kuyruk ---
implement rec_room(r) = r.qs.1 + ROOM_MSG <= EVQ_CAP

implement rec_count(r) = r.qs.1 - r.qs.0

implement rec_cur(r) = r.cur

implement rec_pop(r) = let
    val @(h, n) = r.qs
in
    if h < n then let
        val () = r.cur := w32_ev_at(r.q, h)
    in
        if h + 1 < n then r.qs := @(h + 1, n) else r.qs := @(0, 0)
    end else
        r.cur := w32_plain_ev(WevOther())
end

fn is_key_press(k: WinEvKind):<> bool =
    case+ k of
    | WevKeyPress() => true
    | WevConfigure() => false
    | WevClient() => false
    | WevKeyRelease() => false
    | WevPen() => false
    | WevButtonPress() => false
    | WevButtonRelease() => false
    | WevMotion() => false
    | WevOther() => false
    | WevOutOfRange() => false
    | WevFocusOut() => false
    | WevExpose() => false

implement rec_peek(r) = let
    val @(h, n) = r.qs
in
    if h < n then let
        val ev = w32_ev_at(r.q, h)
        val i = ev.inp
    in
        @{present = true, is_press = is_key_press(i.kind), key = i.key, key_time = i.key_time}
    end else
        @{present = false, is_press = false, key = KeyOtherName(), key_time = 0UL}
end

// --- Basili tuslar ---
implement btn_down(d, b) =
    case+ b of
    | BtnLeft() => btn_held(d.l)
    | BtnMiddle() => btn_held(d.m)
    | BtnRight() => btn_held(d.r)
    | BtnNone() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false

implement btn_held(s) =
    case+ s of
    | BtnHeld() => true
    | BtnFree() => false

implement btns_set(d, b, s) =
    case+ b of
    | BtnLeft() => @{l = s, m = d.m, r = d.r}
    | BtnMiddle() => @{l = d.l, m = s, r = d.r}
    | BtnRight() => @{l = d.l, m = d.m, r = s}
    | BtnNone() => d
    | BtnWheelUp() => d
    | BtnWheelDown() => d

implement btns_any(d) = btn_held(d.l) || btn_held(d.m) || btn_held(d.r)

fn lift{n:nat | n < EVQ_CAP}(q: !EvQ, n: int(n), s: BtnState, x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word32):<!wrt>
    [k:int | n <= k; k <= n + 1] int(k) =
    case+ s of
    | BtnHeld() => w32_ev_push(q, n, w32_point_ev(WevButtonRelease(), x, y, b, ms))
    | BtnFree() => n

implement lift_all(q, n, d, x, y, ms) = let
    val n1 = lift(q, n, d.l, x, y, BtnLeft(), ms)
    val n2 = lift(q, n1, d.m, x, y, BtnMiddle(), ms)
in
    lift(q, n2, d.r, x, y, BtnRight(), ms)
end

// --- Pencereye bakis ---
// 0 boyutlu alan simge durumundaki penceredir: boyut degismez (X11 de simgelemede olay yazmaz).
fn look_size{h:nat}{n:nat | h <= n; n < EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2), w0: int, h0: int):<!wrt>
    #[n2:int | n <= n2; n2 <= n + 1] void = let
    val @(okw, w) = screen_extent_try(w0)
    val @(okh, h) = screen_extent_try(h0)
    val @(a, n) = r.qs
in
    if okw * okh then let
        val () = r.size_bad := false
        val old = r.size
    in
        if (w > 0) * (h > 0) * ((w != old.w) + (h != old.h)) then let
            val s = @{w = w, h = h}: Size
            val () = r.size := s
        in
            r.qs := @(a, w32_ev_push(r.q, n, w32_size_ev(s)))
        end else
            ()
    end else if r.size_bad then
        ()
    else let
        val () = r.size_bad := true
    in
        r.qs := @(a, w32_ev_push(r.q, n, w32_plain_ev(WevOutOfRange())))
    end
end

fn look_focus{h:nat}{n:nat | h <= n; n < EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2), focus: bool):<!wrt>
    #[n2:int | n <= n2; n2 <= n + 1] void = let
    val was = r.focus
    val @(a, n) = r.qs
    val () = r.focus := focus
in
    if was * not(focus) then r.qs := @(a, w32_ev_push(r.q, n, w32_plain_ev(WevFocusOut()))) else ()
end

fn mouse_lift{h:nat}{n:qix | h <= n; n + 3 <= EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2)):<!wrt>
    #[n2:int | n <= n2; n2 <= n + 3] void = let
    val @(a, n) = r.qs
    val n1 = lift_all(r.q, n, r.mouse.down, r.mouse.x, r.mouse.y, r.mouse.time)
    val () = r.mouse.down := no_btns()
in
    r.qs := @(a, n1)
end

implement w32_look(r, o) = let
    val () = look_size(r, o.w, o.h)
    val () = look_focus(r, o.focus)
in
    // Basili tus varken yakalama bizde degilse birakma iletisi gelmeyecektir.
    if o.capture then () else mouse_lift(r)
end

// --- Fare ---
fn held_of(w: Word16):<> HeldButton =
    if has_bit(w, MK_MBUTTON) then HeldMiddle()
    else if has_bit(w, MK_RBUTTON) then HeldRight()
    else if has_bit(w, MK_LBUTTON) then HeldLeft()
    else HeldNone()

fn still(s: BtnState, on: bool):<> BtnState = if on then s else BtnFree()
fn gone(s: BtnState, on: bool):<> BtnState = if on then BtnFree() else s

// Hareket iletisi basili tuslari tasir: bizde basili gorunup orada olmayan tusun birakmasi kaybolmustur.
fn mouse_reconcile{h:nat}{n:qix | h <= n; n + 3 <= EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2), w: Word16):<!wrt>
    #[n2:int | n <= n2; n2 <= n + 3] void = let
    val l = has_bit(w, MK_LBUTTON)
    val m = has_bit(w, MK_MBUTTON)
    val g = has_bit(w, MK_RBUTTON)
    val d = r.mouse.down
    val @(a, n) = r.qs
    val n1 = lift_all(r.q, n, @{l = gone(d.l, l), m = gone(d.m, m), r = gone(d.r, g)}, r.mouse.x, r.mouse.y, r.mouse.time)
    val () = r.mouse.down := @{l = still(d.l, l), m = still(d.m, m), r = still(d.r, g)}
in
    r.qs := @(a, n1)
end

fn mouse_at(p: &MouseRec, x: ScreenPos, y: ScreenPos, ms: Word32):<!wrt> void = let
    val () = p.x := x
    val () = p.y := y
    val () = p.time := ms
in
    p.seen := true
end

// Windows imlec oynamadan da hareket iletisi uretir (pencere degisince, yakalama alininca): konum aynıysa olay yazilmaz. Gercek
// hareket konumu en az bir piksel degistirir, yani hicbir hareket atilmaz.
fn mouse_move{h:nat}{n:qix | h <= n; n + ROOM_MOUSE <= EVQ_CAP}(
    r: &W32Rec(h, n) >> W32Rec(h, n2), x: ScreenPos, y: ScreenPos, w: Word16, ms: Word32
):<!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_MOUSE] CapAct = let
    val was = btns_any(r.mouse.down)
    val () = mouse_reconcile(r, w)
    val same = r.mouse.seen * (x = r.mouse.x) * (y = r.mouse.y)
    val () = mouse_at(r.mouse, x, y, ms)
    val act = (if was then (if btns_any(r.mouse.down) then CapKeep() else CapDrop()) else CapKeep()): CapAct
in
    if same then act
    else let
        val @(a, n) = r.qs
        val () = r.qs := @(a, w32_ev_push(r.q, n, w32_move_ev(x, y, held_of(w), ms)))
    in
        act
    end
end

// Basma: once basincsiz aygit ornegi (son kalemin basinci ve silgi ucu fare vurusuna gecmez), sonra tus. Zaten basili gorunen
// tusun birakmasi kaybolmustur: once o yazilir.
fn mouse_press{h:nat}{n:qix | h <= n; n + 3 <= EVQ_CAP}(
    r: &W32Rec(h, n) >> W32Rec(h, n2), x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word32
):<!wrt> #[n2:int | n < n2; n2 <= n + 3] CapAct = let
    val @(a, n) = r.qs
    val d = r.mouse.down
    val n1 = (
        if btn_down(d, b) then w32_ev_push(r.q, n, w32_point_ev(WevButtonRelease(), r.mouse.x, r.mouse.y, b, ms)) else n
    ): [k:int | n <= k; k <= n + 1] int(k)
    val () = mouse_at(r.mouse, x, y, ms)
    val n2 = w32_ev_push(r.q, n1, w32_pen_ev(TipNib(), ~1, false))
    val n3 = w32_ev_push(r.q, n2, w32_point_ev(WevButtonPress(), x, y, b, ms))
    val d1 = btns_set(d, b, BtnHeld())
    val () = r.mouse.down := d1
    val () = r.qs := @(a, n3)
in
    if btns_any(d1) then CapTake() else CapKeep()
end

fn is_none_btn(b: MouseBtn):<> bool =
    case+ b of
    | BtnNone() => true
    | BtnLeft() => false
    | BtnMiddle() => false
    | BtnRight() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false

// Birakma: basilmasi bildirilmemis (ya da birakilmasi onceden yazilmis) tusunki yazilmaz.
fn mouse_release{h:nat}{n:qix | h <= n; n < EVQ_CAP}(
    r: &W32Rec(h, n) >> W32Rec(h, n2), x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word32
):<!wrt> #[n2:int | n <= n2; n2 <= n + 1] CapAct = let
    val d = r.mouse.down
    val () = mouse_at(r.mouse, x, y, ms)
in
    if btn_down(d, b) || is_none_btn(b) then let
        val @(a, n) = r.qs
        val d1 = btns_set(d, b, BtnFree())
        val () = r.mouse.down := d1
        val () = r.qs := @(a, w32_ev_push(r.q, n, w32_point_ev(WevButtonRelease(), x, y, b, ms)))
    in
        if btns_any(d) then (if btns_any(d1) then CapKeep() else CapDrop()) else CapKeep()
    end else
        CapKeep()
end

// Konum istemci koordinatidir: isaretli 16 bit her zaman ScreenPos icindedir.
implement w32_mouse(r, k, b, w, ms) = let
    val x = sign16(w.ll)
    val y = sign16(w.lh)
in
    case+ k of
    | MkMove() => mouse_move(r, x, y, w.wl, ms)
    | MkPress() => mouse_press(r, x, y, b, ms)
    | MkRelease() => mouse_release(r, x, y, b, ms)
    | MkWheel() => CapKeep()
    | MkKeyDown() => CapKeep()
    | MkKeyUp() => CapKeep()
    | MkSysKeyDown() => CapKeep()
    | MkSysKeyUp() => CapKeep()
    | MkPointer() => CapKeep()
    | MkPaint() => CapKeep()
    | MkNote() => CapKeep()
    | MkQuit() => CapKeep()
    | MkOther() => CapKeep()
end

// --- Tekerlek ---
// Ekran koordinati -> istemci koordinati. Ikisi de dis degerdir: aralik disi olan reddedilir.
implement client_pos(v, o) = let
    val @(okv, a) = screen_pos_try(v)
    val @(oko, b) = screen_pos_try(o)
in
    if okv * oko then screen_pos_try(a - b) else @(false, 0)
end

// Bir centik: basma + birakma (X11 her centikte ayni cifti yazar).
fun notches{k:nat}{n:nat | n + 2 * k <= EVQ_CAP} .<k>. (
    q: !EvQ, n: int(n), k: int(k), x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word32
):<!wrt> int(n + 2 * k) =
    if k > 0 then let
        val n1 = w32_ev_push(q, n, w32_point_ev(WevButtonPress(), x, y, b, ms))
        val n2 = w32_ev_push(q, n1, w32_point_ev(WevButtonRelease(), x, y, b, ms))
    in
        notches(q, n2, k - 1, x, y, b, ms)
    end else
        n

// Yon degisince artik sifirdan baslar.
fn wheel_sum(left: WheelLeft, d: [d:int | ~32767 <= d; d <= 32768] int(d)):<> [v:int | ~32886 <= v; v <= 32887] int(v) =
    if (d > 0) * (left < 0) then d else if (d < 0) * (left > 0) then d else left + d

// WM_MOUSEWHEEL: 120 bir centiktir; hassas tekerlekler daha kucuk adimlar yollar, artik saklanir. Arti deger ileri (yukari)
// donustur; burada arti asagidir. Hicbir adim atilmaz ve kirpilmaz: en cok WHEEL_STEPS centik.
implement w32_wheel(r, w, o, ms) = let
    val @(okx, x) = client_pos(sign16(w.ll), o.ox)
    val @(oky, y) = client_pos(sign16(w.lh), o.oy)
    val @(a, n) = r.qs
in
    if okx * oky then let
        val v = wheel_sum(r.mouse.wheel, ~sign16(w.wh))
        val () = mouse_at(r.mouse, x, y, ms)
    in
        if v >= 0 then let
            val () = r.mouse.wheel := v mod WHEEL_DELTA
        in
            r.qs := @(a, notches(r.q, n, v / WHEEL_DELTA, x, y, BtnWheelDown(), ms))
        end else let
            val u = ~v
            val () = r.mouse.wheel := ~(u mod WHEEL_DELTA)
        in
            r.qs := @(a, notches(r.q, n, u / WHEEL_DELTA, x, y, BtnWheelUp(), ms))
        end
    end else
        r.qs := @(a, w32_ev_push(r.q, n, w32_plain_ev(WevOutOfRange())))
end

// --- Klavye ---
// Sanal tus kodu klavye duzenine gore atanir: VK_Z o duzende Z yazan tustur (Turkce Q ve F), rakamlar ust siradir.
fn key_char(vk: Word16):<> natLte(127) =
    if (vk >= 48) * (vk <= 57) then vk                  // '0'..'9'
    else if (vk >= 65) * (vk <= 70) then vk + 32        // 'A'..'F' -> 'a'..'f'
    else if (vk >= VK_NUMPAD0) * (vk <= VK_NUMPAD9) then vk - 48
    else if vk = VK_BACK then 8
    else if vk = VK_RETURN then 13                      // sayi tus takiminin Enter'i da bu koddur
    else 0

fn ctrl_on(m: Mods):<> bool = m.rctrl || (m.lctrl && not(m.ralt))

fn key_name(vk: Word16, m: Mods):<> KeyName =
    if vk = VK_ESCAPE then KeyEscape()
    else if vk = VK_SPACE then KeySpace()
    else if vk = 90 then (                              // 'Z'
        if ctrl_on(m) then (if m.shift then KeyRedo() else KeyUndo()) else KeyOtherName()
    ) else KeyOtherName()

implement w32_key_hit(vk, m) = @{name = key_name(vk, m), ch = key_char(vk)}

// Otomatik tekrar: Windows basmayi yineler, birakma yollamaz. X11 her tekrarda ayni zamanli birakma + basma cifti yazar; ayni cift
// burada uretilir (window/step_pure.dats paired_press onu tanir, bosluk basili kalir).
implement w32_key{h}{n}(r, down, w, m, ms) = let
    val h = w32_key_hit(w.wl, m)
    val @(a, n) = r.qs
in
    if down then let
        val n1 = (if has_bit(w.lh, KF_REPEAT) then w32_ev_push(r.q, n, w32_key_ev(WevKeyRelease(), h, ms)) else n): [k:int | n <= k; k <= n + 1] int(k)
    in
        r.qs := @(a, w32_ev_push(r.q, n1, w32_key_ev(WevKeyPress(), h, ms)))
    end else
        r.qs := @(a, w32_ev_push(r.q, n, w32_key_ev(WevKeyRelease(), h, ms)))
end
