/* tests/proofs/kern_layout.c: src/ui/layout.dats isabet testleri (uretilen C; sys/nzfloat ayri birim). Girdi imlec
   konumu: ScreenPos tamsayisinin float'i (ui girisinde i2f) ya da her float. */
#include "proof.h"
#include "ui_layout_dats.c"

typedef __typeof__(ui_swatch_rect(0.0f, 0)) rect;
typedef __typeof__(ui_hit_swatch(0.0f, 0.0f)) bint;

static float screen_pos(void) {
  int i = nondet_int();
  MP_ASSUME_TYPE(i >= -65535 && i <= 65535); /* ScreenPos */
  return (float)i;
}
static int inside(float mx, float my, rect r) {
  return mx >= r.atslab__x && mx <= r.atslab__x + r.atslab__w && my >= r.atslab__y && my <= r.atslab__y + r.atslab__h;
}

/* hit_swatch <-> swatch_rect: her float imlecte isabet (true, i) ise i. kutu imleci icerir ve daha kucuk indeksli kutu
   icermez; ret ise hicbir kutu icermez (cizilen kutu = tiklanan kutu). */
void p_hit_swatch(void) {
  float mx = nondet_float(), my = nondet_float();
  bint h = ui_hit_swatch(mx, my);
  int first = -1;
  for (int i = 0; i < 12; i++)
    if (first < 0 && inside(mx, my, ui_swatch_rect(0.0f, i))) first = i;
  MP_CHECK(h.atslab__0 ? (h.atslab__1 == first) : (first < 0 && h.atslab__1 == 0), "hit_swatch == ilk kapsayan kutu");
  MP_END();
}

/* track_frac / sv_value_at: ScreenPos imlecte [0, 1] (NaN yok); her float imlecte [0, 1] ya da NaN (yalniz NaN girdi). */
void p_track_sv(void) {
  float m = screen_pos();
  float a = ui_track_frac(m), b = ui_sv_value_at(m);
  MP_CHECK(a >= 0.0f && a <= 1.0f && b >= 0.0f && b <= 1.0f, "ScreenPos -> [0, 1]");
  float x = nondet_float();
  float c = ui_track_frac(x), d = ui_sv_value_at(x);
  MP_CHECK(((c >= 0.0f && c <= 1.0f) || f_isnan(x)) && ((d >= 0.0f && d <= 1.0f) || f_isnan(x)), "her float -> [0, 1] ya da NaN<-NaN");
  MP_END();
}
