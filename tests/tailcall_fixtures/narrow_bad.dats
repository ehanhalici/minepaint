(* T007 fikstur: sahip (NARROW_OWNERS) disinda daraltan donusumler bayraklanmali: size_t -> int, double -> float,
   int -> float, int -> uchar, lint -> ulint, ulint -> uint, float -> int. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn n_sz(x: size_t): int = g0uint2int_size_int(x)

fn n_d2f(x: double): float = g0float2float_double_float(x)

fn n_i2f(x: int): float = g0int2float_int_float(x)

fn n_uc(x: int): uchar = int2uchar0(x)

fn n_l2ul(x: lint): ulint = g0int2uint_lint_ulint(x)

fn n_ul2u(x: ulint): uint = g0uint2uint_ulint_uint(x)

fn n_f2i(x: float): int = g0float2int_float_int(x)

implement main0() = println!(n_sz(i2sz(1)), n_d2f(1.0), n_i2f(2), n_uc(3) = n_uc(3), n_l2ul(4L), n_ul2u(5UL), n_f2i(6.0f))
