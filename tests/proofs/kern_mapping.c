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

/* eval_segment t-bicimi (2026-12-14): t = unitf_clamp((x - x0) / (x1 - x0)), d = y1 - y0; t < 1 - t ise y0 + t d,
   degilse y1 - (1 - t) d. Alan [SINIR, tipte degil]: x NaN degil (+-inf dahil her deger), |x0|,|x1|,|y0|,|y1| <= 2^126
   (farklar sonlu; x0 ile x1 her sirada, esit de olabilir). Egri noktalari firca tablolarindan gelir (sonlu, kucuk).
   El argumani (y0 < y1; tersi simetrik): d = fl(y1 - y0) >= 0 ve d <= (y1 - y0)(1 + 2^-24). Ilk kolda t < 1/2:
   0 <= fl(t d) <= fl(d / 2) ve y0 + d / 2 <= y1 (tam), yuvarlama monoton -> y0 <= sonuc <= y1. Ikinci kolda t >= 1/2,
   s = 1 - t tam (Sterbenz), s <= 1/2: ayni sinir y1'den asagi. `t < 1 - t` <-> t < 1/2 (t < 1/2 iken fl(1 - t) >= 1/2).
   Reddedilen bicimler (rastgele 2e8 ornek, -ffp-contract=off; bu ozellik onlarda YANLIS):
     y0 + t (y1 - y0)         : karsi ornek y0 = -1, y1 = 5 * 2^-26 (0x1.4p-24), t = 1 -> 2^-23 > y1 (d yukari yuvarlanir)
     (1 - t) y0 + t y1        : karsi ornek y0 = 0x1.28p+5, y1 = 0x1.7p+5, t = 0x1.4568b8p-25 -> 0x1.27fffep+5 < y0
   Eski libmypaint bicimi ((y1 (x - x0) + y0 (x1 - x)) / (x1 - x0)) icin tam aralik da YANLISTI (x = x0 = 2^-149,
   x1 = 2.524509e-29, y0 = 0x1.04b6b8p-32, y1 = -1.018413 -> y0'in 1 ulp ustu) ve gevsek sinir CBMC'de bitmemisti. */
static int seg_dom(float v) { return v >= -0x1p126f && v <= 0x1p126f; }
static void seg_between(float x, float x0, float y0, float x1, float y1) {
  float r = L_draw_engine_mapping__eval_segment(x, x0, y0, x1, y1);
  float lo = y0 < y1 ? y0 : y1, hi = y0 < y1 ? y1 : y0;
  MP_CHECK(!f_isnan(r) && lo <= r && r <= hi, "eval_segment: sonuc NaN degil ve tam [min(y0,y1), max(y0,y1)] icinde");
}
/* Ana ozellik: alanin tamami (CBMC 41 s, 2026-12-14 tek kosu). */
void p_eval_segment_between(void) {
  float x = nondet_float(), x0 = nondet_float(), y0 = nondet_float(), x1 = nondet_float(), y1 = nondet_float();
  MP_ASSUME_TYPE(!f_isnan(x) && seg_dom(x0) && seg_dom(x1) && seg_dom(y0) && seg_dom(y1));
  seg_between(x, x0, y0, x1, y1);
  MP_END();
}
/* Uclar tam: x0 != x1 iken x = x0 -> y0, x = x1 -> y1 (IEEE esitligi; t = 0 ve t = (x1 - x0) / (x1 - x0) = 1 tam). */
void p_eval_segment_ends(void) {
  float x0 = nondet_float(), y0 = nondet_float(), x1 = nondet_float(), y1 = nondet_float();
  MP_ASSUME_TYPE(seg_dom(x0) && seg_dom(x1) && seg_dom(y0) && seg_dom(y1) && x0 != x1);
  float r0 = L_draw_engine_mapping__eval_segment(x0, x0, y0, x1, y1);
  float r1 = L_draw_engine_mapping__eval_segment(x1, x0, y0, x1, y1);
  MP_CHECK(r0 == y0 && r1 == y1, "eval_segment: x = x0 -> y0, x = x1 -> y1");
  MP_END();
}
