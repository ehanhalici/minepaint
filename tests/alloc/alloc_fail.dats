// G25: ayirici NULL dondurmez; tahsis hatasi yapilandirilmis olumcul satir + exit(70).
// MINEPAINT_ALLOC_FAIL_AT yalniz MINEPAINT_MEMALLOC_TEST_HOOKS ile derlenen test ayiricisinda vardir.
// beklenen-rc: 70
// beklenen: "level":"fatal","event":"alloc_failed","status":"failed","op":"malloc"
// ortam: MINEPAINT_ALLOC_FAIL_AT=1
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0() = let
    val xs = $list_vt{int}(1, 2, 3)
    val () = println!("durmadi: ", list_vt_is_cons(xs))
in
    list_vt_free(xs)
end
