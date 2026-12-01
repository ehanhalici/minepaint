// check_rules.py --selftest fiksturu (G03d): kayan bolme sys/nzfloat.dats disinda. `beklenen: KURAL` isaretli
// satirlar raporlanmali; tipli yol (nzf_div + posf_lit) ve tamsayi bolmesi raporlanmaz.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn fx_half(x: float): float = x / 2.0f // beklenen: G03d

fn fx_inv(x: float): float = 1.0f / x // beklenen: G03d

fn fx_prelude(a: double, b: double): double = g0float_div(a, b) // beklenen: G03d

fn f_div(a: float, b: float): float = a // beklenen: G03d

fn fx_typed(x: float): float = nzf_div(x, posf_lit(FL_2()))

fn fx_int{i:nat}(i: int(i)): int = i / 2
