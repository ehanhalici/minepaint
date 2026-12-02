// T003 fikstur (eski tests/runtime/int_div_min_neg1_unproved: baglama-reddi): INT_MIN / -1 tasmasi kanitsiz (prelude) int islemiyle yazilmis.
// Baglama kapisi yoktur; uretilen C'de `atspre_g0int_div_int(` bulunmasi scripts/check_tailcall.py T003 ile REDDEDILIR
// (selftest bu fiksturde tam bu ismi bekler). Kanitli yol sys/bounded_int.hats.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val m = ~2147483647 - argc
    val r = g0int_div_int(m, 0 - argc)
in
    println!("sardi: ", r)
end
