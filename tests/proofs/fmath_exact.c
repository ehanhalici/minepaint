/* tests/proofs/fmath_exact.c
   sys/fmath.dats kesin islevlerinin ispatlari, patsopt'un URETTIGI C uzerinde (u_sys_fmath.c birimi; ayna yok). Girdi
   her float bit deseni (NaN, +-inf, alt normal, +-0 dahil); alan kisiti yok.
   fm_floorf: r = floor(x) (IEEE 754 roundToIntegralTowardNegative): x sonlu ise r tamsayi degerli, r <= x < r + 1
     (|x| < 2^23 iken r + 1 double'da kesin; |x| >= 2^23 iken r = x), isaret x'inki (floor(+-0) = +-0, -1 < x < 0 -> -1, 0 < x < 1 -> +0); +-inf -> x (bit bit);
     NaN -> NaN.
   fm_fabsf: NaN olmayan x icin r = |x| tam (bitler x & 0x7fffffff: +-0 -> +0, +-inf -> +inf); NaN -> NaN (isaret
     belirsiz).
   proofs.list satirlari: fmath.floorf_exact, fmath.fabsf_exact. */
#include "proof.h"

float S_fm_floorf(float);
float S_fm_fabsf(float);

static uint32_t fb(float f) { uint32_t u; memcpy(&u, &f, 4); return u; }

void p_floorf_exact(void) {
  float x = nondet_float();
  uint32_t ux = fb(x);
  float r = S_fm_floorf(x);
  uint32_t ur = fb(r);
  if (x != x) {
    MP_CHECK(r != r, "NaN -> NaN");
  } else if (x > 3.40282347e38f || x < -3.40282347e38f) {
    MP_CHECK(ur == ux, "+-inf -> x");
  } else {
    double rd = (double)r, xd = (double)x;
    /* tamsayi degerli: |r| >= 2^23 ise binary32'de zaten tamsayi; degilse (long long) donusumu kesin ve geri esit */
    int integral = (r >= 8388608.0f || r <= -8388608.0f) || (double)(long long)rd == rd;
    MP_CHECK(integral, "r tamsayi degerli");
    if (x >= 8388608.0f || x <= -8388608.0f)
      MP_CHECK(ur == ux, "|x| >= 2^23: x tamsayi, floor(x) = x");
    else
      MP_CHECK(rd <= xd && xd < rd + 1.0, "r <= x < r + 1 (|r| <= 2^23: r + 1 kesin)");
    MP_CHECK((ur >> 31) == (ux >> 31), "isaret x'inki (+-0 dahil)");
  }
  MP_END();
}

void p_fabsf_exact(void) {
  float x = nondet_float();
  uint32_t ux = fb(x);
  float r = S_fm_fabsf(x);
  if (x != x)
    MP_CHECK(r != r, "NaN -> NaN");
  else
    MP_CHECK(fb(r) == (ux & 0x7fffffffu), "NaN degil: r = |x| tam (+-0 -> +0, +-inf -> +inf)");
  MP_END();
}
