// src/draw_engine/helpers.dats
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/fmath.sats"
staload "sys/nzfloat.sats"
staload "draw_engine/color.sats"
staload "draw_engine/helpers.sats"

fn f_add(a: float, b: float):<> float = g0float_add(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul(a, b)

// Üstel Sönümleme (Exponential Decay) - Saf ATS2, Guard Clause
implement engine_exp_decay(T_const, t) = let
    val @(off, tc) = posf_le_test(T_const, FL_0_001())
in
    if off then
        0.0f
    else
        fm_expf(nzf_div(0.0f - t, tc))
end

// HSV -> RGB (motor girdisi): ton [0,1) dilimine, doygunluk ve deger [0,1] araligina oturtulur (unitf_clamp: libmypaint
// birim kirpmasi, tipli kurucu), donusumu draw_engine/color.dats yapar.
implement engine_hsv_to_rgb(h_in, s_in, v_in) = let
    val h0 = f_sub(h_in, fm_floorf(h_in))
    val hue = if h0 = 1.0f then 0.0f else h0
in
    hsv_to_rgb(hue, nzf_val(unitf_clamp(s_in)), nzf_val(unitf_clamp(v_in)))
end
