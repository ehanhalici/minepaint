// G20/G27: sifira bolme denetlenir; "event":"int_overflow" (op div_int) yazip durur.
// modul: sys
// beklenen-rc: 70
// beklenen: "event":"int_overflow".*"op":"div_int"
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val d = argc - 1
    val r = g0int_div_int(100, d)
in
    println!("durmadi: ", r)
end
