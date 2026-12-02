// T004 fikstur (eski tests/runtime/float_div_unproved: baglama-reddi): kayan bolme sys/nzfloat.dats disinda prelude
// islemiyle yazilmis (bolen 0.0f olabilir). Baglama kapisi yoktur; uretilen C'de `atspre_g0float_div_float(` bulunmasi
// scripts/check_tailcall.py T004 ile REDDEDILIR. Kanitli yol: sys/nzfloat.sats nzf_div (bolen NzF(s), s >= 0) / dlit_div.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val d = g0float_sub_float(g0int2float_int_float(argc), 1.0f)
    val r = g0float_div_float(1.0f, d)
in
    println!("baglandi: ", r)
end
