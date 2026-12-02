/* tests/proofs/kern_color.c: src/draw_engine/color.dats (uretilen C; sys/nzfloat ayri birim olarak baglanir). */
#include "proof.h"
#include "draw_engine_color_dats.c"

typedef __typeof__(hsv_to_rgb(0.0f, 0.0f, 0.0f)) rgb3;

static float unit_in(void) {
  float x = nondet_float();
  MP_ASSUME_TYPE(x >= 0.0f && x <= 1.0f); /* sozlesme: h, s, v / r, g, b in [0, 1] (sonlu) */
  return x;
}
static int in01(float x) { return x >= 0.0f && x <= 1.0f; } /* NaN degil ve [0, 1] */

/* hue_floor: her float icin [0, 6) (tipte) ve [0, 6) icindeki hh icin floor(hh). */
void p_hue_floor(void) {
  float hh = nondet_float();
  int i = L_draw_engine_color__hue_floor(hh);
  MP_CHECK(i >= 0 && i < 6, "hue_floor in [0, 6)");
  MP_CHECK(!(hh >= 0.0f && hh < 6.0f) || ((float)i <= hh && hh < (float)i + 1.0f), "hue_floor == floor(hh) [0,6)'da");
  MP_END();
}

/* hsv_to_rgb: h, s, v in [0, 1] -> r, g, b in [0, 1] (NaN yok). */
void p_hsv_to_rgb(void) {
  float h = unit_in(), s = unit_in(), v = unit_in();
  rgb3 c = hsv_to_rgb(h, s, v);
  MP_CHECK(in01(c.atslab__0) && in01(c.atslab__1) && in01(c.atslab__2), "hsv_to_rgb: [0,1]^3 -> [0,1]^3, NaN yok");
  MP_END();
}

/* hsv_to_rgb her float girdide: UB yok (float->int donusumu yok; sektor tablosu indeksi tipte). */
void p_hsv_to_rgb_any(void) {
  rgb3 c = hsv_to_rgb(nondet_float(), nondet_float(), nondet_float());
  (void)c;
  MP_END();
}

/* rgb_to_hsv: r, g, b in [0, 1] -> h, s, v in [0, 1] (NaN yok); her bolen >= 1e-5 ya da > 0 (tipte, burada CBMC). */
void p_rgb_to_hsv(void) {
  float r = unit_in(), g = unit_in(), b = unit_in();
  rgb3 c = rgb_to_hsv(r, g, b);
  MP_CHECK(in01(c.atslab__0) && in01(c.atslab__1) && in01(c.atslab__2), "rgb_to_hsv: [0,1]^3 -> [0,1]^3, NaN yok");
  MP_END();
}
