// T003 fikstur (eski tests/runtime/int_overflow_unproved: baglama-reddi): toplama tasmasi (INT_MAX + 1) kanitsiz (prelude) int islemiyle yazilmis.
// Baglama kapisi yoktur; uretilen C'de `atspre_g1int_add_int(` bulunmasi scripts/check_tailcall.py T003 ile REDDEDILIR
// (selftest bu fiksturde tam bu ismi bekler). Kanitli yol sys/bounded_int.hats.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val big = 2147483646 + argc
    val r = big + 1
in
    println!("sardi: ", r)
end
