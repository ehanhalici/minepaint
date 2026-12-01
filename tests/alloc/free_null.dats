// G25: NULL serbest birakma sessizce yutulmaz; free_invalid + exit(70).
// beklenen-rc: 70
// beklenen: "event":"free_invalid","status":"failed","reason":"free_null"
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun heap_free(p: ptr): void = "ext#heap_free"

implement main0() = let
    val () = heap_free(the_null_ptr)
in
    println!("durmadi")
end
