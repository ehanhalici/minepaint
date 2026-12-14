/* tests/proofs/fmath_exact.c
   sys/fmath.dats kesin islevlerinin ispatlari, patsopt'un URETTIGI C uzerinde (u_sys_fmath.c birimi; ayna yok). Girdi
   her float bit deseni (NaN, +-inf, alt normal, +-0 dahil); alan kisiti yok.
   fm_floorf: r = floor(x) (IEEE 754 roundToIntegralTowardNegative): x sonlu ise r tamsayi degerli, r <= x < r + 1
     (|x| < 2^23 iken r + 1 double'da kesin; |x| >= 2^23 iken r = x), isaret x'inki (floor(+-0) = +-0, -1 < x < 0 -> -1, 0 < x < 1 -> +0); +-inf -> x (bit bit);
     NaN -> NaN.
   fm_fabsf: NaN olmayan x icin r = |x| tam (bitler x & 0x7fffffff: +-0 -> +0, +-inf -> +inf); NaN -> NaN (isaret
     belirsiz).
   powf_unit (alan: b, e UnitF = [0, 1] ya da NaN): kollar bit bit (b = 1 ya da e = +-0 -> 1; e = 1 -> b; NaN -> NaN;
     b = +-0 -> +0) ve sinif (sonuc [0, 1] ya da NaN). Genel kolun (0 < b < 1, 0 < e < 1: log/exp cekirdekleri) NaN'sizligi
     ve b <= r <= 1 iddiasi CBMC'de 3000 sn'de bitmedi; sadiklik (< 1 ulp) CBMC'de ifade edilemez (gercek log/exp yok):
     el argumani sys/fmath.dats powf_unit yorumunda, olcum tests/fmath (MPFR RNDD/RNDU).
   fm_hypotf ozel kollari: bir arguman +-inf -> +inf (digeri NaN olsa da), degilse NaN -> NaN. Sonlu kolun dogru
     yuvarlamasi CBMC'de bitmedi (uctan uca tamsayi denetleyicisiyle 3000 sn, us bantlari ve tek kare lemmasi 1200 sn;
     double carpimi + 128 bit tam denetim cozucuye agir): MPFR testiyle sinanan (2e9 zor + 1e9 rastgele cift).
   proofs.list satirlari: fmath.floorf_exact, fmath.fabsf_exact, fmath.powf_unit, fmath.hypotf_special. */
#include "proof.h"

float S_fm_floorf(float);
float S_fm_fabsf(float);
float S_powf_unit(float, float);
float S_fm_hypotf(float, float);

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

static int unit_or_nan(float x) { return (x >= 0.0f && x <= 1.0f) || x != x; }

void p_powf_unit(void) {
  float b = nondet_float(), e = nondet_float();
  MP_ASSUME_TYPE(unit_or_nan(b) && unit_or_nan(e));
  float r = S_powf_unit(b, e);
  MP_CHECK(unit_or_nan(r), "sonuc UnitF");
  if (b == 1.0f || e == 0.0f)
    MP_CHECK(f_bits(r) == 0x3f800000u, "pow(1, e) = pow(b, +-0) = 1 (NaN arguman olsa da)");
  else if (e == 1.0f)
    MP_CHECK(f_bits(r) == f_bits(b), "e = 1 -> b aynen (NaN ve -0 dahil)");
  else if (b != b || e != e)
    MP_CHECK(r != r, "NaN -> NaN");
  else if (b == 0.0f)
    MP_CHECK(f_bits(r) == 0u, "b = +-0, 0 < e < 1 -> +0");
  MP_END();
}

/* p_hypotf_special yalniz sonsuz/NaN kollarini iddia eder; sonlu kolun __builtin_sqrt'i (mp_sqrt) burada her double
   olabilir (en kotu durum; kollarin iddiasi sqrt sonucuna bagli degil). */
double __builtin_sqrt(double x) { (void)x; return nondet_double(); }

void p_hypotf_special(void) {
  float x = nondet_float(), y = nondet_float();
  uint32_t ux = f_bits(x) & 0x7fffffffu, uy = f_bits(y) & 0x7fffffffu;
  MP_ASSUME_TYPE(ux >= 0x7f800000u || uy >= 0x7f800000u);
  float r = S_fm_hypotf(x, y);
  if (ux == 0x7f800000u || uy == 0x7f800000u)
    MP_CHECK(f_bits(r) == 0x7f800000u, "bir arguman +-inf -> +inf (digeri NaN olsa da)");
  else
    MP_CHECK(r != r, "NaN girdi (sonsuz yok) -> NaN");
  MP_END();
}
