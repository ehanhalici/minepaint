(* T003 fikstur: bounded_int.hats ICINDE olmayan her genis/dar isaretli prelude islemi bayraklanmali: lint/llint/ssize
   islemleri, succ/pred, ve bounded_int.hats'in kanitli int32 ilkelinin AYNI adina elle yazilmis bir baglama
   (muafiyet adin kendisine degil, uretilen C'deki kaynagina baglidir). *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

extern fun raw_add32(x: int, y: int): int = "mac#atspre_g0int_add_int32"

fn l_add(x: lint, y: lint): lint = g0int_add_lint(x, y)

fn ll_mul(x: llint, y: llint): llint = g0int_mul_llint(x, y)

fn z_sub(x: ssize_t, y: ssize_t): ssize_t = g0int_sub_ssize(x, y)

fn i_succ(x: int): int = g0int_succ_int(x)

fn i_pred(x: int): int = g0int_pred_int(x)

implement main0() = println!(raw_add32(1, 2), l_add(1L, 2L), ll_mul(3LL, 4LL), i_succ(1), i_pred(2))
