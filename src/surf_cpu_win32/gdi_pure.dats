// src/surf_cpu_win32/gdi_pure.dats
// SAF: dikdortgenin satir seridi ve gonderimin sonucu (gdi_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "gfx_cpu/blend_pure.hats"
staload "win/image_box.sats"
staload "surf_cpu_win32/gdi_pure.sats"

// h w = y0 w + (y1 - y0) w + (h - y1) w; uc terim de dogaldir.
implement band_of{w,h}{n}{x0,x1,y0,y1}(d, x0, x1, y0, y1) = let
    val @(pf | w, _) = d
    val r = y1 - y0
    prval above = mul_istot{y0,w}()
    prval () = mul_nat_nat_nat(above)
    prval inside = mul_istot{y1 - y0,w}()
    prval () = mul_pos_pos_pos(inside)
    prval below = mul_istot{h - y1,w}()
    prval () = mul_nat_nat_nat(below)
    prval () = mul_isfun(mul_distribute2(mul_distribute2(above, inside), below), pf)
    val o = mul_bounded(above | y0, w)
in
    @(
        above, inside |
        @{off = o, rows = r, lines = g1int2uint_int_uint(r), tall = g1int2uint_int_ulint(r), cols = g1int2uint_int_ulint(x1 - x0)}
    )
end

implement send_fate(sent, released) =
    if sent then (if released then SendDone() else SendDcKept()) else SendShort()

implement fate_shown(f) =
    case+ f of
    | SendIdle() => true
    | SendDone() => true
    | SendDcKept() => true
    | SendNoDc() => false
    | SendShort() => false

implement trail_new() = @{last = SendIdle(), told = false}

implement trail_next(t, f) =
    case+ f of
    | SendIdle() => t
    | SendDone() => trail_new()
    | SendNoDc() => @{last = f, told = t.told}
    | SendShort() => @{last = f, told = t.told}
    | SendDcKept() => @{last = f, told = t.told}

implement trail_due(t) =
    if t.told then
        false
    else (
        case+ t.last of
        | SendIdle() => false
        | SendDone() => false
        | SendNoDc() => true
        | SendShort() => true
        | SendDcKept() => true
    )

implement trail_told(t) = @{last = t.last, told = true}

implement fate_line(f) =
    case+ f of
    | SendIdle() => ""
    | SendDone() => ""
    | SendNoDc() =>
        "{\"level\":\"warn\",\"event\":\"gdi_present\",\"status\":\"failed\",\"reason\":\"no_device_context\",\"fallback\":\"resend_next_frame\"}"
    | SendShort() =>
        "{\"level\":\"warn\",\"event\":\"gdi_present\",\"status\":\"failed\",\"reason\":\"rows_not_sent\",\"fallback\":\"resend_next_frame\"}"
    | SendDcKept() =>
        "{\"level\":\"warn\",\"event\":\"gdi_present\",\"status\":\"rejected\",\"reason\":\"device_context_not_released\",\"fallback\":\"ignored\"}"
