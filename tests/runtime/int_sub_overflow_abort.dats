// G20/G27: isaretli cikarma tasmasi (INT_MIN - 1) sarmaz; "op":"sub_int", exit(70).
// modul: sys
// beklenen-rc: 70
// beklenen: "event":"int_overflow","status":"failed","op":"sub_int","a":-2147483648,"b":1
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val m = ~2147483647 - argc
    val r = m - argc
in
    println!("sardi: ", r)
end
