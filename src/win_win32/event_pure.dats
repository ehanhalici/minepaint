// src/win_win32/event_pure.dats
// SAF: tarafsiz olay kayitlarinin kuruculari ve kalem basinci (yuz: win_win32/w32_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/nzfloat.sats"
staload "sys/screen_px.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "win_win32/w32_pure.sats"

fn no_time():<> ClockSec = @{clk = 0.0}

// Tasiyici kayit: butun turler bos olaydan kurulur, yalniz kendi alanlarini yazar.
fn carry(i: WinInput):<> W32Ev = @{inp = i, tip = TipNib(), pen = ~1, press = false, touch = false}

implement w32_plain_ev(k) = carry(win_input_blank(k, no_time()))

// Ileti zamani: 32 bit milisaniye (GetMessageTime ile ayni sayac) -> saniye; 49.7 gunde sarar (X11 ile ayni).
fn ms_sec(ms: Word32):<> EventSec = @{esec = dlit_div(card32_to_double(g1uint2uint_uint_ulint(ms)), FL_1000())}

fn pointer(k: WinEvKind, x: ScreenPos, y: ScreenPos, b: MouseBtn, held: HeldButton, ms: Word32):<> W32Ev =
    carry(
        @{
            kind = k, x = x, y = y, w = 0, h = 0, button = b, held = held, key = KeyOtherName(), key_time = 0UL, ch = 0,
            client = ClientOtherMsg(), now = no_time(), etime = ms_sec(ms)
        }
    )

implement w32_point_ev(k, x, y, b, ms) = pointer(k, x, y, b, HeldNone(), ms)

implement w32_move_ev(x, y, held, ms) = pointer(WevMotion(), x, y, BtnNone(), held, ms)

fn key_kind(press: bool):<> WinEvKind = if press then WevKeyPress() else WevKeyRelease()

implement w32_key_ev(press, h, ms) =
    @{
        inp = @{
            kind = key_kind(press), x = 0, y = 0, w = 0, h = 0, button = BtnNone(), held = HeldNone(), key = h.name,
            key_time = g0uint2uint_uint_ulint(ms), ch = h.ch, client = ClientOtherMsg(), now = no_time(), etime = @{esec = 0.0}
        },
        tip = TipNib(), pen = ~1, press = press, touch = false
    }

implement w32_size_ev(s) =
    carry(
        @{
            kind = WevConfigure(), x = 0, y = 0, w = s.w, h = s.h, button = BtnNone(), held = HeldNone(), key = KeyOtherName(),
            key_time = 0UL, ch = 0, client = ClientOtherMsg(), now = no_time(), etime = @{esec = 0.0}
        }
    )

implement w32_close_ev() =
    carry(
        @{
            kind = WevClient(), x = 0, y = 0, w = 0, h = 0, button = BtnNone(), held = HeldNone(), key = KeyOtherName(),
            key_time = 0UL, ch = 0, client = ClientClose(), now = no_time(), etime = @{esec = 0.0}
        }
    )

implement w32_pen_ev(tip, p, touch) = @{inp = win_input_blank(WevPen(), no_time()), tip = tip, pen = p, press = false, touch = touch}

implement w32_pen_pressure(p, touch) =
    if p >= 0 then let
        val @(_, v) = dbl_range_div(int2double_exact(p), 1024.0)
        val f = double2float_round(v)
    in
        (* clamp: dokunus aninda en az 0.05 basinc (win_x11 ile ayni); ret anlami yoktur *)
        if touch && g0float_lt(f, 0.05f) then 0.05f else f
    end else
        input_get_default_pressure()

implement w32_ev_input(e, now) = let
    var i: WinInput = e.inp
    val () = i.now := now
in
    i
end
