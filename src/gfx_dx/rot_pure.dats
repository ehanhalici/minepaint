// src/gfx_dx/rot_pure.dats
// SAF: derece -> (cos, sin) (rot_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_dx/rot_pure.sats"

// |r| <= 45 derece. Katsayilar Chebyshev dugumlerinden, en yakin binary32'ye yuvarlanmis (gfx_cpu/rot_pure.dats ile ayni).
fn small_sin(r: float):<> float = let
    val t = r * r
in
    r * (0.017453292f - t * (8.860953e-7f - t * (1.3493915e-11f - t * 9.621951e-17f)))
end

fn small_cos(r: float):<> float = let
    val t = r * r
in
    1.0f - t * (1.5230871e-4f - t * (3.8663224e-9f - t * (3.9254648e-14f - t * 2.1064087e-19f)))
end

// 0 <= a <= 180. 90 - a ve 180 - a KESINDIR (terimlerin orani 1/2 ile 2 arasinda: Sterbenz).
fn half_turn(a: float):<> @(float, float) =
    if a < 45.0f then @(small_cos(a), small_sin(a))
    else if a <= 135.0f then @(small_sin(90.0f - a), small_cos(90.0f - a))
    else @(0.0f - small_cos(180.0f - a), small_sin(180.0f - a))

// Yarim turdan fazlasi ters yonde 360 - h'dir (o da kesin).
fn full_turn(h: float):<> @(float, float) =
    if h <= 180.0f then half_turn(h) else let
        val @(c, s) = half_turn(360.0f - h)
    in
        @(c, 0.0f - s)
    end

implement dx_cos_sin(deg) =
    if deg < 0.0f then let
        val @(c, s) = full_turn(0.0f - deg)
    in
        @(c, 0.0f - s)
    end else
        full_turn(deg)
