// src/sys/ret.dats
// Yuz: sys/ret.sats. Saf (etkisiz) siniflayicilar ve zaman donusumu; govdeler libc.dats / window/effects.dats'taki
// eski ifadelerin birebir aynisidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "sys/ret.sats"
#include "sys/bounded_uint.hats"
#include "sys/narrow.hats"

implement ret_zero(r) = r = 0

implement ret_nonneg(r) = r >= 0

implement ret_eq(r, expected) = r = expected

implement ret_ne(r, other) = r != other

implement ret_pos(r) = r > 0

implement ret_nonzero(r) = r != 0

implement ret_eq_either(r, a, b) = (r = a) || (r = b)

implement ulint_is_zero(u) = u = 0UL

implement ptr_same(a, b) = a = b

implement ret_both(a, b) = a && b

implement ret_fits(r, cap) = (r >= 0) && (r < cap)

implement timespec_seconds(sec, nsec) = let
    val s = lint2double_round(sec)
    val n = lint2double_round(nsec)
in
    g0float_add_double(s, dlit_div(n, FL_1000000000()))
end

implement usec_to_sec(usec) = g0uint2int_uint_lint(g1uint_div_uint(usec, 1000000u))

implement usec_to_nsec(usec) =
    g0uint2int_uint_lint(bounded_umul(g1uint_mod_uint(usec, 1000000u), 1000u))
