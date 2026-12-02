// T003 fikstur (eski tests/runtime/int_div_zero_unproved: baglama-reddi): sifira bolme kanitsiz (prelude) int islemiyle yazilmis.
// Baglama kapisi yoktur; uretilen C'de `atspre_g0int_div_int(` bulunmasi scripts/check_tailcall.py T003 ile REDDEDILIR
// (selftest bu fiksturde tam bu ismi bekler). Kanitli yol sys/bounded_int.hats.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val d = argc - 1
    val r = g0int_div_int(100, d)
in
    println!("durmadi: ", r)
end
