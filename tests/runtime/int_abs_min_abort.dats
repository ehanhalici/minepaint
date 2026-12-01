// G20/G27: abs(INT_MIN) temsil edilemez; "op":"abs_int", exit(70).
// modul: sys
// beklenen-rc: 70
// beklenen: "event":"int_overflow","status":"failed","op":"abs_int","a":-2147483648,"b":0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val m = ~2147483647 - argc
    val r = abs(m)
in
    println!("sardi: ", r)
end
