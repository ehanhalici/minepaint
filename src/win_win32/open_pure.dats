// src/win_win32/open_pure.dats
// SAF: pencere acilisinin kararlari (yuz: win_win32/open_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "sys/screen_px.sats"
staload "win_win32/open_pure.sats"

implement dpi_scale(dpi0) = let
    val dpi = airlock_uint(dpi0)
in
    if dpi = 0u then @{q = 4, seen = DpiMissing()}
    else if (dpi >= 84u) * (dpi <= 299u) then
        @{q = (uint2int_exact(dpi) + 12) / 24, seen = DpiOk()}
    else
        @{q = 4, seen = DpiOdd()}
end

implement span_or(ok, lo, hi, else_) = let
    val @(ok1, a) = screen_pos_try(lo)
    val @(ok2, b) = screen_pos_try(hi)
in
    if (ok != 0) * ok1 * ok2 then let
        val d = b - a
    in
        if (d > 0) * (d <= SCREEN_PX_MAX) then d else else_
    end else
        else_
end

implement extent_or0(v0) = let
    val @(ok, v) = atom_try(v0)
in
    if ok then (
        if v <= 65535UL then let
            val @(_, e) = screen_extent_try(ulint2int_exact(v))
        in
            e
        end else
            0
    ) else
        0
end

implement w32_extent_of(v) = let
    val @(_, e) = screen_extent_try(v)
in
    e
end
