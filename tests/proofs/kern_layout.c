/* tests/proofs/kern_layout.c: src/ui/layout.dats isabet testleri (uretilen C; sys/nzfloat ayri birim). Girdi imlec
   konumu tamsayidir: LocalPx ([-131070, 131070]) x ScreenPos ([-65535, 65535]) tip degismezi. Cizilen kutu kayan
   dikdortgendir (tamsayi yerlesimden turetilmis). */
#include "proof.h"
#include "ui_layout_dats.c"

typedef __typeof__(ui_swatch_rect(0.0f, 0)) rect;
typedef __typeof__(ui_hit_swatch(0, 0)) bint;

static int local_px(void) {
  int i = nondet_int();
  MP_ASSUME_TYPE(i >= -131070 && i <= 131070); /* LocalPx */
  return i;
}
static int screen_pos(void) {
  int i = nondet_int();
  MP_ASSUME_TYPE(i >= -65535 && i <= 65535); /* ScreenPos */
  return i;
}
static int inside(int mx, int my, rect r) {
  float fx = (float)mx, fy = (float)my;
  return fx >= r.atslab__x && fx <= r.atslab__x + r.atslab__w && fy >= r.atslab__y && fy <= r.atslab__y + r.atslab__h;
}

/* hit_swatch <-> swatch_rect: her LocalPx x ScreenPos imlecte isabet (true, i) ise i. kutu imleci icerir ve daha kucuk
   indeksli kutu icermez; ret ise hicbir kutu icermez (cizilen kayan kutu = tiklanan tamsayi kutu). */
void p_hit_swatch(void) {
  int mx = local_px(), my = screen_pos();
  bint h = ui_hit_swatch(mx, my);
  int first = -1;
  for (int i = 0; i < 12; i++)
    if (first < 0 && inside(mx, my, ui_swatch_rect(0.0f, i))) first = i;
  MP_CHECK(h.atslab__0 ? (h.atslab__1 == first) : (first < 0 && h.atslab__1 == 0), "hit_swatch == ilk kapsayan kutu");
  MP_END();
}

/* track_frac_w (sw = DOCK_W = 250) / sv_value_at: LocalPx / ScreenPos imlecte [0, 1] (NaN yok). */
void p_track_sv(void) {
  int m = local_px(), v = screen_pos();
  float a = ui_track_frac_w(m, 250), b = ui_sv_value_at(v);
  MP_CHECK(a >= 0.0f && a <= 1.0f && b >= 0.0f && b <= 1.0f, "imlec -> [0, 1]");
  MP_END();
}
