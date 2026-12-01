// G20/G27: isaretli int tasmasi sarmaz; "event":"int_overflow" yazip durur (checked_int.cats).
// modul: sys
// beklenen-rc: 70
// beklenen: "event":"int_overflow".*"op":"add_int"
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val big = 2147483646 + argc
    val r = big + 1
in
    println!("sardi: ", r)
end
