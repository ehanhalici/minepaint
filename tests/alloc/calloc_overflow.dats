// G25: calloc boyut carpimi tasarsa sarmaz; alloc_failed + exit(70).
// beklenen-rc: 70
// beklenen: "event":"alloc_failed","status":"failed","op":"calloc"
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun c_calloc(n: size_t, sz: size_t): ptr = "mac#atsruntime_calloc_user"

implement main0() = let
    val big = g0uint_pred_size(i2sz(0))
    val half = g0uint_add_size(g0uint_div_size(big, i2sz(2)), i2sz(1))
    val p = c_calloc(half, i2sz(4))
in
    println!("durmadi: ", p)
end
