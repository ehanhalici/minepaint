// src/sys/ret.dats
// Yuz: sys/ret.sats. Saf (etkisiz) siniflayicilar; govdeler libc.dats / window/effects.dats'taki
// eski ifadelerin birebir aynisidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/ret.sats"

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
