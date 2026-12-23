// src/gfx_cpu/blend_pure.hats
// SAF: karisim cekirdeginin govdeleri (yuz ve denklem: blend_pure.sats). Yalniz gfx_cpu birimleri icerir.
#ifndef MINEPAINT_BLEND_PURE_HATS
#define MINEPAINT_BLEND_PURE_HATS

#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/blend_pure.sats"

implement{} mul_bounded(pf | x, y) = let
    prval () = mul_elim(pf)
in
    bounded_mul(x, y)
end

implement{} blend_px{ca,cr,cg,cb}{s}{a,r,g,b}(d, c, s) = let
    // kaynak terimleri: 0 <= cr s, cg s, cb s <= ca s <= CQ_MAX s
    prval qs = mul_make{CQ_MAX,s}()
    prval () = mul_elim(qs)
    prval sa = mul_istot{ca,s}()
    prval sr = mul_istot{cr,s}()
    prval sg = mul_istot{cg,s}()
    prval sb = mul_istot{cb,s}()
    prval () = mul_mono(sa, qs)
    prval () = mul_mono(sr, sa)
    prval () = mul_mono(sg, sa)
    prval () = mul_mono(sb, sa)
    // hedef terimleri: 0 <= r k, g k, b k <= a k <= 255 k,  k = 65536 - s
    prval qk = mul_make{255,COVER_MAX - s}()
    prval () = mul_elim(qk)
    prval ka = mul_istot{a,COVER_MAX - s}()
    prval kr = mul_istot{r,COVER_MAX - s}()
    prval kg = mul_istot{g,COVER_MAX - s}()
    prval kb = mul_istot{b,COVER_MAX - s}()
    prval () = mul_mono(ka, qk)
    prval () = mul_mono(kr, ka)
    prval () = mul_mono(kg, ka)
    prval () = mul_mono(kb, ka)
    val k = COVER_MAX - s
    val na = (mul_bounded(sa | c.ca, s) + mul_bounded(ka | uchar2int1(d.pa), k) * 128 + 4194304) / 8388608
    val nr = (mul_bounded(sr | c.cr, s) + mul_bounded(kr | uchar2int1(d.pr), k) * 128 + 4194304) / 8388608
    val ng = (mul_bounded(sg | c.cg, s) + mul_bounded(kg | uchar2int1(d.pg), k) * 128 + 4194304) / 8388608
    val nb = (mul_bounded(sb | c.cb, s) + mul_bounded(kb | uchar2int1(d.pb), k) * 128 + 4194304) / 8388608
in
    @{pb = uchar_of_byte(nb), pg = uchar_of_byte(ng), pr = uchar_of_byte(nr), pa = uchar_of_byte(na)}
end

#endif
