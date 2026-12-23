/* tests/proofs/kern_xi2.c: src/win_x11/xi2_pure.dats pressure_normalize (uretilen C; sys/nzfloat ayri birim). */
#include "proof.h"
#include "win_x11_xi2_pure_dats.c"

/* Her (raw, min, max) double icin: bolen hic +-0 degil (dbl_range_div), double->float donusumu tanimli, sonuc [0, 1]
   ya da NaN; NaN yalniz bir girdi NaN ya da sonsuz farki (inf - inf) iken. */
void p_pressure_normalize(void) {
  double raw = nondet_double(), lo = nondet_double(), hi = nondet_double();
  float p = xi2_pressure_normalize(raw, lo, hi);
  MP_CHECK((p >= 0.0f && p <= 1.0f) || f_isnan(p), "pressure_normalize in [0, 1] ya da NaN");
  MP_CHECK(!(d_finite(raw) && d_finite(lo) && d_finite(hi) && d_finite(hi - lo) && d_finite(raw - lo)) || !f_isnan(p),
           "sonlu girdi ve sonlu farklar -> NaN yok");
  MP_END();
}
