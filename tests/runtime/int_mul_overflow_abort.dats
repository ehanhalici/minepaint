// G20/G27: isaretli carpma tasmasi sarmaz; "op":"mul_int" ve islenenler yazilir, exit(70).
// modul: sys
// beklenen-rc: 70
// beklenen: "event":"int_overflow","status":"failed","op":"mul_int","a":65536,"b":65536
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val a = 65535 + argc
    val r = a * a
in
    println!("sardi: ", r)
end
