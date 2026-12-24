// tests/win_win32/driver.dats
// modul: win_win32
// Win32 pencere arka ucunun iki sinamasinin ortak yarisi: win/win.sats yuzuyle pencere acilir, olaylar uygulamanin sirasiyla
// (win_pending, sayisi kadar win_next + win_decode; kalem olayinda win_pen_sample) okunur ve her biri C surucusune verilir
// (drv_emit; metni o yazar). Ayni program sahte Win32 ile (tests/windows/win32_harness.c) ve wine'da (window_main.c) kosar.
//
// Kanitlar derlemede silinir ve CONN_IO'yu yalniz window/window.dats uretir: burada ayni C adlari kanitsiz bildirilir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "ui/ui.sats"
staload "win/win_event_pure.sats"
staload W = "win/win.sats"
staload "win_state.sats"

extern fun link_open():<!exn,!ref,!wrt> Option_vt($W.WinLink) = "ext#win_link_open"
extern fun link_close(l: $W.WinLink):<!exn,!ref,!wrt> void = "ext#win_link_close"
extern fun window_open(l: !$W.WinLink, c: !$W.WinCfg, w: int, h: int, t: string):<!exn,!ref,!wrt> $W.WinOpened = "ext#win_window_open"
extern fun window_close(l: !$W.WinLink, id: $W.WinId):<!exn,!ref,!wrt> void = "ext#win_window_close"
extern fun cfg_free(c: $W.WinCfg):<!exn,!ref,!wrt> void = "ext#win_cfg_free"
extern fun conn_start(l: $W.WinLink, id: $W.WinId):<!exn,!ref,!wrt> $W.WinConn = "ext#win_start"
extern fun conn_stop(c: $W.WinConn):<!exn,!ref,!wrt> @($W.WinLink, $W.WinId) = "ext#win_stop"
extern fun pending(c: !$W.WinConn):<!exn,!ref,!wrt> PendingCount = "ext#win_pending"
extern fun next(c: !$W.WinConn, ev: &int? >> int):<!exn,!ref,!wrt> void = "ext#win_next"
extern fun peek(c: !$W.WinConn, ev: &int? >> int?):<!exn,!ref,!wrt> PeekInfo = "ext#win_peek"
extern fun pen_sample(c: !$W.WinConn, ev: &int, now: ClockSec, inp: !InputState):<!exn,!ref,!wrt> void = "ext#win_pen_sample"

extern fun drv_scale(q: int, verdict: int): void = "ext#"
extern fun drv_emit(
    kind: int, x: int, y: int, w: int, h: int, btn: int, held: int, key: int, key_time: ulint, ch: int, close: int, etime: double,
    pressure: UnitF, eraser: bool, paired: bool
): void = "ext#"

datavtype Drv = DRV of ($W.WinConn, InputState)
extern fun drv_open(w: int, h: int): Option_vt(Drv) = "ext#"
extern fun drv_drain(d: !Drv, now: double): int = "ext#"
extern fun drv_close(d: Drv): void = "ext#"

fn kind_no(k: WinEvKind): int =
    case+ k of
    | WevConfigure() => 0 | WevClient() => 1 | WevKeyPress() => 2 | WevKeyRelease() => 3 | WevPen() => 4 | WevButtonPress() => 5
    | WevButtonRelease() => 6 | WevMotion() => 7 | WevOther() => 8 | WevOutOfRange() => 9 | WevFocusOut() => 10 | WevExpose() => 11

fn btn_no(b: MouseBtn): int =
    case+ b of
    | BtnNone() => 0 | BtnLeft() => 1 | BtnMiddle() => 2 | BtnRight() => 3 | BtnWheelUp() => 4 | BtnWheelDown() => 5

fn held_no(b: HeldButton): int =
    case+ b of HeldNone() => 0 | HeldLeft() => 1 | HeldMiddle() => 2 | HeldRight() => 3

fn key_no(k: KeyName): int =
    case+ k of KeyOtherName() => 0 | KeyEscape() => 1 | KeySpace() => 2 | KeyUndo() => 3 | KeyRedo() => 4

fn close_no(k: ClientMsg): int = case+ k of ClientClose() => 1 | ClientOtherMsg() => 0 | ClientSave() => 2
fn is_eraser(t: StylusTip): bool = case+ t of TipEraser() => true | TipNib() => false
fn verdict_no(v: [k:int] ScaleVerdict(k)): int = case+ v of ScaleAccepted() => 0 | ScaleMissing() => 1 | ScaleOutOfRange() => 2

implement drv_open(w, h) =
    case+ link_open() of
    | ~None_vt() => None_vt()
    | ~Some_vt(l) => let
            val c = W32_CFG()
            val o = window_open(l, c, w, h, "MinePaint")
            val () = cfg_free(c)
            val () = drv_scale(o.scale.q, verdict_no(o.scale.verdict))
        in
            if o.ok then Some_vt(DRV(conn_start(l, o.id), input_state_new())) else let
                val () = window_close(l, o.id)
                val () = link_close(l)
            in
                None_vt()
            end
        end

fn read1(c: !$W.WinConn, inp: !InputState, now: ClockSec): void = let
    var ev: int
    val () = next(c, ev)
    val i = $W.win_decode(c, ev, now)
    val pen = kind_no(i.kind) = 4
    val () = if pen then pen_sample(c, ev, now, inp)
    var pk: int?
    val p = peek(c, pk)
    val paired = p.present && p.is_press && (key_no(p.key) = 2) && (key_no(i.key) = 2) && (p.key_time = i.key_time)
in
    drv_emit(
        kind_no(i.kind), i.x, i.y, i.w, i.h, btn_no(i.button), held_no(i.held), key_no(i.key), i.key_time, i.ch, close_no(i.client),
        i.etime.esec, input_get_pressure(now, inp), is_eraser(input_stylus_tip(now, inp)), paired
    )
end

fun drain{n:nat} .<n>. (c: !$W.WinConn, inp: !InputState, now: ClockSec, n: int(n)): void =
    if n > 0 then let
        val () = read1(c, inp, now)
    in
        drain(c, inp, now, n - 1)
    end

implement drv_drain(d, now) = let
    val+ @DRV(c, inp) = d
    val () = $W.win_tick(c, @{clk = now})
    val @(_, n) = pending(c)
    val () = drain(c, inp, @{clk = now}, n)
    prval () = fold@(d)
in
    n
end

implement drv_close(d) = let
    val+ ~DRV(c, inp) = d
    val () = input_state_free(inp)
    val @(l, id) = conn_stop(c)
    val () = window_close(l, id)
in
    link_close(l)
end
