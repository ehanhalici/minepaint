// T003 fikstur (eski tests/runtime/int_mul_overflow_unproved: baglama-reddi): carpma tasmasi kanitsiz (prelude) int islemiyle yazilmis.
// Baglama kapisi yoktur; uretilen C'de `atspre_g1int_mul_int(` bulunmasi scripts/check_tailcall.py T003 ile REDDEDILIR
// (selftest bu fiksturde tam bu ismi bekler). Kanitli yol sys/bounded_int.hats.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val a = 65535 + argc
    val r = a * a
in
    println!("sardi: ", r)
end
