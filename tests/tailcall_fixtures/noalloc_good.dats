(* T006 fikstur: kok na_root_good iki cagri seviyesi boyunca hicbir tahsis eden cagriya ulasmaz. Beklenen: sessiz. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fun na_leaf_good(x: int): int = x

fun na_mid_good(x: int): int = na_leaf_good(x)

fun na_root_good(x: int): int = na_mid_good(x)

implement main0() = println!(na_root_good(1))
