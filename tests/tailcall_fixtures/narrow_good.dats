(* T007 fikstur: kayipsiz donusumler (LOSSLESS, LOSSLESS_G1) sahip disinda serbesttir: int -> double, float ->
   double, int -> lint, dogal int -> size_t (g1int2uint), uchar -> int / uint. Hicbir T007 bayragi beklenmez. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn w_i2d(x: int): double = g0int2float_int_double(x)

fn w_f2d(x: float): double = g0float2float_float_double(x)

fn w_i2l(x: int): lint = g0int2int_int_lint(x)

fn w_i2sz{i:nat}(x: int(i)): size_t(i) = g1int2uint_int_size(x)

fn w_uc2i(x: uchar): int = uchar2int0(x)

fn w_uc2u(x: uchar): uint = uchar2uint0(x)

implement main0() = println!(w_i2d(1), w_f2d(2.0f), w_i2l(3), w_i2sz(4))

// uchar kaynakli donusumler cagrilmadan da uretilir (ust duzey fn); uchar kurmak int2uchar0 (daraltma) isterdi.
