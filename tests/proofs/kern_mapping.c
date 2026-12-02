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

/* eval_segment ara deger: x0 < x1, x in [x0, x1], hepsi sonlu ve |.| <= 2^K iken sonuc [min(y0,y1), max(y0,y1)]
   icinde mi? (aday ozellik; sonuc raporda) */
void p_eval_segment_between(void) {
  float x = nondet_float(), x0 = nondet_float(), y0 = nondet_float(), x1 = nondet_float(), y1 = nondet_float();
  MP_ASSUME_TYPE(x0 < x1 && x0 <= x && x <= x1);
  MP_ASSUME_TYPE(x0 >= -64.0f && x1 <= 64.0f && y0 >= -64.0f && y0 <= 64.0f && y1 >= -64.0f && y1 <= 64.0f);
  float r = L_draw_engine_mapping__eval_segment(x, x0, y0, x1, y1);
  float lo = y0 < y1 ? y0 : y1, hi = y0 < y1 ? y1 : y0;
  MP_CHECK(r >= lo && r <= hi, "eval_segment: x in [x0,x1] -> sonuc [min y, max y]");
  MP_END();
}
