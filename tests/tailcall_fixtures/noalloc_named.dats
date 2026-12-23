(* T006 fikstur: nn_ask calloc'u dogrudan cagirir (sonucu NULL olabilir) ve birakir. nn_ask adli istisna iken nn_root temizdir;
   istisna yokken yol nn_root -> nn_ask -> calloc yazilarak bayraklanir. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun nn_calloc(n: size_t, sz: size_t): ptr = "mac#calloc"
extern fun nn_free(p: ptr): void = "mac#free"

fun nn_ask(x: int): int = let
    val p = nn_calloc(i2sz(1), i2sz(4))
    val () = nn_free(p)
in
    x
end

fun nn_root(x: int): int = nn_ask(x)

implement main0() = println!(nn_root(1))
