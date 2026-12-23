// src/win_wl/scale_pure.dats
// SAF: mantiksal <-> fiziksel piksel ve olcek karari (yuz: win_wl/wl_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/screen_px.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/wl_pure.sats"

// i * q (q 4..12): cozucu iki degiskenin carpimini kanitlayamaz, her q icin sabit carpan dogrusaldir.
fn mul_q{i:int | ~16776960 <= i; i <= 16776960}(i: int(i), q: ScaleQ):<> [p:int | ~201323520 <= p; p <= 201323520; i < 0 || p >= 0] int(p) =
    if q = 4 then i * 4
    else if q = 5 then i * 5
    else if q = 6 then i * 6
    else if q = 7 then i * 7
    else if q = 8 then i * 8
    else if q = 9 then i * 9
    else if q = 10 then i * 10
    else if q = 11 then i * 11
    else i * 12

// Yuzey koordinati (24.8, mantiksal) -> fiziksel piksel: floor(v * q / 1024).
implement phys_pos(w, q) = let
    val v = w.f8
in
    if (v >= ~16776960) * (v <= 16776960) then screen_pos_try(bounded_fdiv1024(mul_q(v, q))) else @(false, 0)
end

// Mantiksal boy -> fiziksel: (l * q + 2) / 4; SCREEN_PX_MAX'i asan boy 0 (bilinmiyor) sayilir.
implement phys_len(l, q) = let
    val p = (mul_q(l, q) + 2) / 4
in
    if p <= SCREEN_PX_MAX then p else 0
end

// v / q (q 4..12): ayni nedenle sabit bolenlerle.
fn div_q{v:nat | v <= 262146}(v: int(v), q: ScaleQ):<> [r:nat | 4 * r <= v] int(r) =
    if q = 4 then v / 4
    else if q = 5 then v / 5
    else if q = 6 then v / 6
    else if q = 7 then v / 7
    else if q = 8 then v / 8
    else if q = 9 then v / 9
    else if q = 10 then v / 10
    else if q = 11 then v / 11
    else v / 12

// Fiziksel boy -> mantiksal: (p * 4 + q / 2) / q. log_len (phys_len l) = l (wl.scale_round ispati).
implement log_len(p, q) = let
    val l = div_q(p * 4 + q / 2, q)
in
    if l <= SCREEN_PX_MAX then l else SCREEN_PX_MAX
end

// Olcek karari: fractional-scale (1/120) varsa o, yoksa wl_output.scale, yoksa 1. q = yarim yukari (s / 30); [4, 12] disi
// ret (ok = false, q = 4; kirpma yok): goruntu bilesimcide olceklenir, pencerenin gorunen boyu degismez.
implement scale_pick(frac, out) = let
    val s = (if frac > 0u then frac else if (out >= 1) * (out <= 100) then bounded_umul(g1int2uint_int_uint(out), 120u) else 120u): Word
in
    if s <= 100000u then let
        val q = (uint2int_exact(s) + 15) / 30
    in
        if (q >= 4) * (q <= 12) then @{q = q, ok = true} else @{q = 4, ok = false}
    end else
        @{q = 4, ok = false}
end

implement phys_size(s, q) = @{w = phys_len(s.w, q), h = phys_len(s.h, q)}

fn pick(a: ScreenExtent, b: ScreenExtent):<> ScreenExtent = if a > 0 then a else b

implement cfg_sizes(c, q) = let
    val nl = @{w = pick(c.tw, c.cl.w), h = pick(c.th, c.cl.h)}: Size
    val () = c.nl := nl
in
    c.np := phys_size(nl, q)
end
