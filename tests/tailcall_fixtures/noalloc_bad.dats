(* T006 fikstur: kok na_root_bad iki cagri seviyesi asagida (na_mid_bad -> na_leaf_bad) tahsis eder (ref = ATS_MALLOC).
   Beklenen: yol na_root_bad -> na_mid_bad -> na_leaf_bad -> ... -> malloc yazilarak bayraklanir. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fun na_leaf_bad(x: int): int = let
    val r = ref<int>(x)
in
    !r
end

fun na_mid_bad(x: int): int = na_leaf_bad(x)

fun na_root_bad(x: int): int = na_mid_bad(x)

implement main0() = println!(na_root_bad(1))
