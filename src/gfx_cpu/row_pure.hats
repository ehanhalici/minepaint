// src/gfx_cpu/row_pure.hats
// SAF: satir erisiminin govdesi (yuz: frame_pure.sats row_at; sablon: dongu icinde satir ici acilir). Kanit: y < h ise
// (y + 1) w <= h w, yani y w + w <= n.
#ifndef MINEPAINT_ROW_PURE_HATS
#define MINEPAINT_ROW_PURE_HATS

#include "gfx_cpu/blend_pure.hats"
staload "gfx_cpu/frame_pure.sats"

implement{} row_at{w,h,n}{y}(d, y) = let
    val @(pf | w, _) = d
    prval py = mul_istot{y,w}()
    prval () = mul_nat_nat_nat(py)
    prval rest = mul_istot{h - y - 1,w}()
    prval () = mul_nat_nat_nat(rest)
    prval () = mul_isfun(mul_distribute2(mul_add_const{1}(py), rest), pf)
in
    mul_bounded(py | y, w)
end

#endif
