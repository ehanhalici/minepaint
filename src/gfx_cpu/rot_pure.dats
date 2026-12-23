// src/gfx_cpu/rot_pure.dats
// SAF: derece -> (cos, sin) (rot_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
staload "sys/nzfloat.sats"
staload "gfx_cpu/rot_pure.sats"

// r in [-45, 45] derece, t = r^2. Katsayilar cift duyarlikli Chebyshev dugumlerinden, en yakin binary32'ye yuvarlanmis.
fn sin_poly(r: float, t: float):<> float =
    r * (0.017453292f - t * (8.860953e-7f - t * (1.3493915e-11f - t * 9.621951e-17f)))

fn cos_poly(t: float):<> float =
    1.0f - t * (1.5230871e-4f - t * (3.8663224e-9f - t * (3.9254648e-14f - t * 2.1064087e-19f)))

// h = |deg| < 360: k = floor(h / 90 + 1/2) in [0, 4]; r = h - 90 k KESINDIR (90 k kesin; sonuc h'nin ulp'unun kati ve |r| <= h).
// Ceyrek k mod 4 bilesenleri yer degistirir; isaret sinuse geri verilir.
implement deg_cos_sin(deg) = let
    val neg = deg < 0.0f
    val h = (if neg then 0.0f - deg else deg): float
    val k = float_trunc_sat(h * 0.011111111f + 0.5f, 4)
    val kf = int2float_exact(k)
    val r = h - 90.0f * kf
    val t = r * r
    val s0 = sin_poly(r, t)
    val c0 = cos_poly(t)
    val @(c, s) = (
        case+ k mod 4 of
        | 0 => @(c0, s0)
        | 1 => @(0.0f - s0, c0)
        | 2 => @(0.0f - c0, 0.0f - s0)
        | _q => @(s0, 0.0f - c0)
    ): @(float, float)
in
    @(c, if neg then 0.0f - s else s)
end
