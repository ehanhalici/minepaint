/* tests/proofs/kern_brush.c: src/draw_engine/brush.dats yerel cekirdekleri (uretilen C). */
#include "proof.h"
#include "draw_engine_brush_dats.c"

/* clamp_radius: posf_clamp(r, 0.2, 1000): sonuc [0.2, 1000] ya da NaN (yalniz r NaN iken). */
void p_clamp_radius(void) {
  float x = nondet_float();
  float r = L_draw_engine_brush__clamp_radius(x);
  MP_CHECK((r >= 0.2f && r <= 1000.0f) || (f_isnan(r) && f_isnan(x)), "clamp_radius in [0.2, 1000] ya da NaN<-NaN");
  MP_CHECK(f_isnan(x) || (x < 0.2f ? r == 0.2f : x > 1000.0f ? r == 1000.0f : r == x), "clamp_radius kollari");
  MP_END();
}

typedef __typeof__(L_draw_engine_brush__step_fraction(0.0f, 0.0f)) ff2;

/* step_fraction: her girdide bolen todo > 1e-5 (posf_gt_test) -> sifira bolme yok. */
void p_step_fraction_div(void) {
  ff2 r = L_draw_engine_brush__step_fraction(nondet_float(), nondet_float());
  (void)r;
  MP_END();
}

/* step_fraction degerleri. Cagiran (motion_step) yalniz motion_pending iken: moved + todo >= 1. Girdiler: moved in [0, 1)
   (kalan kismi dab), todo >= 0 sonlu (count_dabs_to: nonneg_f). step in (0, 1] kesin dogrudur. GUCLU ozellik frac <= 1
   YANLIS: karsi ornek moved = 0.517513 (0x3F047BC2), todo = 0.482487 (0x3EF7087B) -> step = 0x3EF7087C = todo'nun 1 ulp
   ustu, frac = step/todo > 1 (float yuvarlamasi). nextup(1) siniri da YANLIS: moved = 0.996094 (0x3F7F0000), todo = 0x3B7FFF95 -> frac = 1 + 1.3e-5 (float toplami moved + todo = 1'e yuvarlanir, gercek toplam 1'den kucuk). En kotu durum moved = 1 - 2^-24, todo = 2^-25 (toplam yari yolda cifte yuvarlanir = 1): frac = 2 (ulasilir). DOGRU (kanitlanan) ozellik: frac in [0, 2]. */
void p_step_fraction_range(void) {
  float moved = nondet_float(), todo = nondet_float();
  MP_ASSUME_TYPE(moved >= 0.0f && moved < 1.0f && todo >= 0.0f && todo <= 1e6f && moved + todo >= 1.0f);
  ff2 r = L_draw_engine_brush__step_fraction(moved, todo);
  MP_CHECK(r.atslab__0 > 0.0f && r.atslab__0 <= 1.0f, "step_ddab in (0, 1]");
  MP_CHECK(r.atslab__1 >= 0.0f && r.atslab__1 <= 2.0f, "frac in [0, 2]");
  MP_END();
}
