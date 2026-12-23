// src/win_wl/event_pure.dats
// SAF: tarafsiz olay kayitlarinin kuruculari (yuz: win_wl/wl_pure.sats).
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
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"
staload "win_wl/keymap_pure.sats"
staload "win_wl/wl_pure.sats"

implement no_time() = @{clk = 0.0}

implement plain_ev(k) = @{inp = win_input_blank(k, no_time()), tip = TipNib(), pen = ~1}

fn ms_sec{w:nat | w <= 4294967295}(ms: uint(w)):<> EventSec =
    @{esec = dlit_div(card32_to_double(g1uint2uint_uint_ulint(ms)), FL_1000())}

// Isaretci olayi: tur, konum, tus, zaman.
implement point_ev(k, x, y, b, ms) =
    @{
        inp = @{
            kind = k, x = x, y = y, w = 0, h = 0, button = b, held = HeldNone(), key = KeyOtherName(), key_time = 0UL, ch = 0,
            client = ClientOtherMsg(), now = no_time(), etime = ms_sec(ms)
        },
        tip = TipNib(),
        pen = ~1
    }

implement key_ev(k, h, ms) =
    @{
        inp = @{
            kind = k, x = 0, y = 0, w = 0, h = 0, button = BtnNone(), held = HeldNone(), key = h.name,
            key_time = g0uint2uint_uint_ulint(ms), ch = h.ch, client = ClientOtherMsg(), now = no_time(), etime = @{esec = 0.0}
        },
        tip = TipNib(),
        pen = ~1
    }

implement size_ev(s) =
    @{
        inp = @{
            kind = WevConfigure(), x = 0, y = 0, w = s.w, h = s.h, button = BtnNone(), held = HeldNone(), key = KeyOtherName(),
            key_time = 0UL, ch = 0, client = ClientOtherMsg(), now = no_time(), etime = @{esec = 0.0}
        },
        tip = TipNib(),
        pen = ~1
    }

implement close_ev() =
    @{
        inp = @{
            kind = WevClient(), x = 0, y = 0, w = 0, h = 0, button = BtnNone(), held = HeldNone(), key = KeyOtherName(),
            key_time = 0UL, ch = 0, client = ClientClose(), now = no_time(), etime = @{esec = 0.0}
        },
        tip = TipNib(),
        pen = ~1
    }

implement pen_ev(tip, p) = @{inp = win_input_blank(WevPen(), no_time()), tip = tip, pen = p}
