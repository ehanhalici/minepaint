// src/win_win32/pen_pure.dats
// SAF: kalem ornekleri ve pencere islevinin haberleri (yuz: win_win32/w32_pure.sats).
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

fn no_btns():<> BtnsDown = @{l = BtnFree(), m = BtnFree(), r = BtnFree()}

implement word32(u0) = let
    val u = airlock_uint(u0)
in
    if u <= 4294967295u then u else 0u
end

// Basinc 0..1024'tur (POINTER_PEN_INFO); eksen yoksa ~1.
fn pressure_of(mask: uint, p0: uint):<> PenRaw = let
    val p = airlock_uint(p0)
in
    if has_flag(mask, PEN_MASK_PRESSURE) then (
        (* clamp: belgelenen olcegin ustu tam basinctir; ret anlami yoktur *)
        if p <= 1024u then uint2int_exact(p) else PEN_MAX
    ) else
        ~1
end

// Kalem ters tutuluyor ya da silgi ucu degiyor.
fn tip_of(pen: uint):<> StylusTip =
    if has_flag(pen, PEN_FLAG_INVERTED) || has_flag(pen, PEN_FLAG_ERASER) then TipEraser() else TipNib()

implement pen_of_words(w, ms) =
    @{
        x = sign16(w.ll), y = sign16(w.lh),
        flags = (if has_bit(w.wh, POINTER_MESSAGE_FLAG_INCONTACT) then g1int2uint_int_uint(POINTER_FLAG_INCONTACT) else 0u): uint,
        pen = (if has_bit(w.wh, POINTER_MESSAGE_FLAG_SECONDBUTTON) then g1int2uint_int_uint(PEN_FLAG_BARREL) else 0u): uint,
        mask = 0u, pressure = 0u, time = ms
    }

// Basili tusu olan isaretcinin iletileri turu okunamasa da bizimdir: birakmasi kaybolmaz.
implement pen_is_ours(r, is_pen, id) = is_pen || ((r.pen.id = id) && btns_any(r.pen.down))

fn pen_lift{h:nat}{n:qix | h <= n; n + ROOM_LIFT <= EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2)):<!wrt>
    #[n2:int | n <= n2; n2 <= n + ROOM_LIFT] void = let
    val @(a, n) = r.qs
    val n1 = lift_all(r.q, n, r.pen.down, r.pen.x, r.pen.y, r.pen.time)
    val () = r.pen.down := no_btns()
in
    r.qs := @(a, n1)
end

implement w32_pen_enter(r, id) =
    if r.pen.id = id then () else let
        val () = r.pen.id := id
        val () = r.pen.seen := false
    in
        pen_lift(r)
    end

fn state_of(on: bool):<> BtnState = if on then BtnHeld() else BtnFree()

// Tusun yeni durumu eskisinden farkliysa tek olay. Durum iletiden okunur (basma/birakma iletisi sayilmaz): kaybolan bir ileti
// sonraki ornekte duzelir.
fn edge{n:nat | n < EVQ_CAP}(
    q: !EvQ, n: int(n), was: BtnState, on: bool, x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word32
):<!wrt> [k:int | n <= k; k <= n + 1] int(k) =
    if on then (if btn_held(was) then n else w32_ev_push(q, n, w32_point_ev(WevButtonPress(), x, y, b, ms)))
    else (if btn_held(was) then w32_ev_push(q, n, w32_point_ev(WevButtonRelease(), x, y, b, ms)) else n)

fn pen_moved(p: &PenRec, x: ScreenPos, y: ScreenPos):<> bool = not(p.seen * (p.x = x) * (p.y = y))

fn push_move{n:nat | n < EVQ_CAP}(q: !EvQ, n: int(n), p: &PenRec, ok: bool, x: ScreenPos, y: ScreenPos, ms: Word32):<!wrt>
    [k:int | n <= k; k <= n + 1] int(k) =
    if ok then (
        if pen_moved(p, x, y) then let
            val () = p.x := x
            val () = p.y := y
            val () = p.seen := true
        in
            w32_ev_push(q, n, w32_move_ev(x, y, HeldNone(), ms))
        end else
            n
    ) else
        w32_ev_push(q, n, w32_plain_ev(WevOutOfRange()))

// Bir ornek: basinc, hareket, uc, govde dugmesi. Basinc hep once: hareket ve basma kendi basincini gorur (X11'de ham olay cekirdek
// olaydan once gelir). Uc sol tus, govde dugmesi orta tustur (win_wl BTN_STYLUS ile ayni esleme).
implement w32_pen(r, s, o) = let
    val @(okx, x) = client_pos(s.x, o.ox)
    val @(oky, y) = client_pos(s.y, o.oy)
    val ms = word32(s.time)
    val tip = has_flag(s.flags, POINTER_FLAG_INCONTACT)
    val barrel = has_flag(s.pen, PEN_FLAG_BARREL)
    val d = r.pen.down
    val @(a, n) = r.qs
    val () = r.pen.time := ms
    val n1 = w32_ev_push(r.q, n, w32_pen_ev(tip_of(s.pen), pressure_of(s.mask, s.pressure), tip && not(btn_held(d.l))))
    val n2 = push_move(r.q, n1, r.pen, okx * oky, x, y, ms)
    val n3 = edge(r.q, n2, d.l, tip, r.pen.x, r.pen.y, BtnLeft(), ms)
    val n4 = edge(r.q, n3, d.m, barrel, r.pen.x, r.pen.y, BtnMiddle(), ms)
    val () = r.pen.down := @{l = state_of(tip), m = state_of(barrel), r = d.r}
in
    r.qs := @(a, n4)
end

implement has_history(have) = have > 1u

implement hist_count(have0) = let
    val have = airlock_uint(have0)
in
    (* clamp: iletideki en yeni PEN_HIST ornek okunur; bundan fazlasi ancak program uzun sure takilirsa birikir *)
    if have <= 64u then uint2int_exact(have) else PEN_HIST
end

// Odak: kayip once bakista gorulduyse (w32_look) ikinci kez yazilmaz; arada kaybolup geri gelen odak yalniz bu haberle bilinir.
implement w32_note(r, k, w, timer) = let
    val @(a, n) = r.qs
in
    case+ k of
    | NoteNone() => ()
    | NoteClose() => r.qs := @(a, w32_ev_push(r.q, n, w32_client_ev(ClientClose())))
    | NoteBlur() => if r.focus then r.qs := @(a, w32_ev_push(r.q, n, w32_plain_ev(WevFocusOut()))) else ()
    | NoteExpose() => r.qs := @(a, w32_ev_push(r.q, n, w32_plain_ev(WevExpose())))
    | NoteSave() => r.qs := @(a, w32_ev_push(r.q, n, w32_client_ev(ClientSave())))
    | NotePenLost() => if timer || (w.wl = r.pen.id) then pen_lift(r) else ()
end
