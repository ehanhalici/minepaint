/* tests/proofs/kern_mapping.c: src/draw_engine/mapping.dats yerel cekirdegi eval_segment (uretilen C). */
#include "proof.h"
#include "draw_engine_mapping_dats.c"

/* eval_segment: payda x1 - x0 (nzf_diff_test, NzF(0)) hic +-0 degil (--float-div-by-zero-check), her girdi. */
void p_eval_segment_div(void) {
  float r = L_draw_engine_mapping__eval_segment(nondet_float(), nondet_float(), nondet_float(), nondet_float(),
                                                 nondet_float());
  (void)r;
  MP_END();
}

/* eval_segment ara deger. GUCLU ozellik (sonuc tam [min y, max y] icinde) YANLIS: karsi ornek x = x0 = 2^-149,
   x1 = 2.524509e-29, y0 = 2.371178e-10 (0x2F825B5C), y1 = -1.018413 -> sonuc 0x2F825B5D, hi = y0'in 1 ulp ustu (float
   yuvarlamasi: (y1*(x-x0) + y0*(x1-x))/(x1-x0) x = x0'da bile yuvarlanir). Yalniz 1 ulp genisletilmis aralik da YANLIS:
   x0 = -4.088006e-20, x1 = 4.065758e-20, x = 1.26e-29, y0 = 1.507881e-26, y1 = 6.752756e-39 (denormal) -> sonuc 0 (carpimlar
   alt tasar, hata <= 2^-149; paydaya bolundugu icin |x1 - x0| kucukken mutlak hata buyur: <= 2^-149 / (x1 - x0)).
   ADAY (ISPATLANMADI, BEKLIYOR: 600 s zaman asimi) ozellikler, x0 < x1, x in [x0, x1], |x0|,|x1|,|y| <= 64 iken, sonuc NaN degil ve [min y - s, max y + s] icinde,
   M = max(|y0|, |y1|):
     eval_segment_between      : x1 - x0 >= 2^-100  =>  s = 4 ulp(M) + 2^-48   (alt tasma hatasi 2 * 2^-150 / 2^-100)
     eval_segment_between_tiny : x1 - x0 <  2^-100  =>  s = 4 ulp(M) + 2.0     (2^-149 / (x1 - x0) <= 1; payda >= 2^-149)
   (iki ispat birlikte tum alan; sinir 2^-100 secimi keyfidir.) */
static void eval_seg_check(float slack_abs, int tiny) {
  float x = nondet_float(), x0 = nondet_float(), y0 = nondet_float(), x1 = nondet_float(), y1 = nondet_float();
  MP_ASSUME_TYPE(x0 < x1 && x0 <= x && x <= x1);
  MP_ASSUME_TYPE(x0 >= -64.0f && x1 <= 64.0f && y0 >= -64.0f && y0 <= 64.0f && y1 >= -64.0f && y1 <= 64.0f);
  float den = x1 - x0; /* x1 - x0 >= 2^-149: tam (alt normal) ya da yuvarlanmis, ayrim icin yeterli */
  if (tiny)
    MP_ASSUME_TYPE(den < 0x1p-100f);
  else
    MP_ASSUME_TYPE(den >= 0x1p-100f);
  float r = L_draw_engine_mapping__eval_segment(x, x0, y0, x1, y1);
  float lo = y0 < y1 ? y0 : y1, hi = y0 < y1 ? y1 : y0;
  float ym = (y0 < 0.0f ? -y0 : y0), yn = (y1 < 0.0f ? -y1 : y1);
  if (yn > ym) ym = yn;
  float s = 4.0f * f_ulp(ym) + slack_abs;
  MP_CHECK(!f_isnan(r) && r >= lo - s && r <= hi + s, "eval_segment: x in [x0,x1] -> sonuc [min y - s, max y + s], NaN degil");
  MP_END();
}
void p_eval_segment_between(void) { eval_seg_check(0x1p-48f, 0); }
void p_eval_segment_between_tiny(void) { eval_seg_check(2.0f, 1); }
/* Kaba ama gercek ozellik (aralik siniri bitmiyor): ayni girdi alaninda sonuc NaN degil. */
void p_eval_segment_not_nan(void) {
  float x = nondet_float(), x0 = nondet_float(), y0 = nondet_float(), x1 = nondet_float(), y1 = nondet_float();
  MP_ASSUME_TYPE(x0 < x1 && x0 <= x && x <= x1);
  MP_ASSUME_TYPE(x0 >= -64.0f && x1 <= 64.0f && y0 >= -64.0f && y0 <= 64.0f && y1 >= -64.0f && y1 <= 64.0f);
  float r = L_draw_engine_mapping__eval_segment(x, x0, y0, x1, y1);
  MP_CHECK(!f_isnan(r), "eval_segment: x in [x0,x1] -> NaN degil");
  MP_END();
}
