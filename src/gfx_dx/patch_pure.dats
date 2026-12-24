// src/gfx_dx/patch_pure.dats
// SAF: kopya bolgeleri (patch_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "canvas/layer_box.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_dx/patch_pure.sats"

fn corner{k,n:nat | k < n; n <= 64}(k: int(k), n: int(n)):<> Corner(64 * n) = let
    val x = k * 64
in
    @{lo = g1int2uint_int_uint(x), hi = g1int2uint_int_uint(x + 64)}
end

implement patch_spot(p) =
    @{tx = corner(p.bx, 16), ty = corner(p.by, 16), ax = corner(p.slot mod 64, 64), ay = corner((p.slot / 64) mod 64, 64)}

implement corner_first() = @{lo = 0u, hi = 64u}

implement side_min(a, b) = g1int2uint_int_uint(bounded_min(a, b))

implement dock_rect{w,h}(d, w, h, r) = let
    val x0 = bounded_max(airlock_int(d.px0), 0)
    val x1 = bounded_min(airlock_int(d.px1), w)
    val y1 = bounded_min(airlock_int(d.ph), h)
in
    if (x0 < x1) * (0 < y1) then let
        val () = r := @{x0 = g1int2uint_int_uint(x0), x1 = g1int2uint_int_uint(x1), y1 = g1int2uint_int_uint(y1)}
        prval () = opt_some{RectIn(w, h)}(r)
    in
        true
    end else let
        prval () = opt_none{RectIn(w, h)}(r)
    in
        false
    end
end

implement dock_none() = @{px0 = 0, px1 = 0, pw = 0, ph = 0, win_w = 0}
