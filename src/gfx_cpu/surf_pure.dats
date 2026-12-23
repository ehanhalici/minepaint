// src/gfx_cpu/surf_pure.dats
// SAF: pencere goruntusunun boyutu (surf_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "gfx_cpu/blend_pure.hats"
#include "sys/airlock.hats"
staload "win/image_box.sats"
staload "gfx_cpu/surf_pure.sats"

// h w <= 8192 8192: iki tekduze adim (h w <= 8192 w, 8192 w dogrusal).
implement dim_of(w, h) = let
    (* clamp: goruntu bos olamaz ve tavandan buyuk pencerenin tasan kismi cizilmez *)
    val [w:int] w = bounded_clamp(airlock_int(w), 1, IMAGE_SIDE)
    (* clamp: ayni *)
    val [h:int] h = bounded_clamp(airlock_int(h), 1, IMAGE_SIDE)
    prval pf = mul_istot{h,w}()
    prval () = mul_pos_pos_pos(pf)
    prval top = mul_make{IMAGE_SIDE,w}()
    prval () = mul_elim(top)
    prval () = mul_mono(pf, top)
    val n = mul_bounded(pf | h, w)
in
    @(@(pf | w, h), i2sz(n))
end

implement dim_same(a, b) = let
    val @(_ | w, h) = a
    val @(_ | v, k) = b
in
    (w = v) * (h = k)
end
