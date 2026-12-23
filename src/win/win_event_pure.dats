// src/win/win_event_pure.dats
// Tarafsiz olayin bos degeri (yuz: win/win_event_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "window/input.sats"
staload "sys/time_units.sats"
staload "win/win_event_pure.sats"

implement win_input_blank(k, now) =
    @{
        kind = k,
        x = 0,
        y = 0,
        w = 0,
        h = 0,
        button = BtnNone(),
        held = HeldNone(),
        key = KeyOtherName(),
        key_time = 0UL,
        ch = 0,
        client = ClientOtherMsg(),
        now = now,
        etime = @{esec = 0.0}
    }
