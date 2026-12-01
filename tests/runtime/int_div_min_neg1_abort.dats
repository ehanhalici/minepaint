// G20/G27: INT_MIN / -1 tasar (x86'da SIGFPE); denetim once davranir: "op":"div_int", exit(70).
// modul: sys
// beklenen-rc: 70
// beklenen: "event":"int_overflow","status":"failed","op":"div_int","a":-2147483648,"b":-1
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val m = ~2147483647 - argc
    val r = g0int_div_int(m, 0 - argc)
in
    println!("sardi: ", r)
end
