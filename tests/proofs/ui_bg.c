/* tests/proofs/ui_bg.c: tuval arka plani glClearColor(bg_r, bg_g, bg_b) zinciri (uretilen C). UiState'in bg_* alanlarinin
   (bg_r/g/b ve bg_h/s/v) TUM yazicilari (grep `bg_[rgbhsv] *:=` ve kayit kurulusu, 2026-12-14):
     state.dats ilk degerler 0.07 / 0.0 (literal);
     session.dats bg_of: unit_range ile [0, 1] denetlenmis h, s, v -> hsv_to_rgb (k.hsv_to_rgb; ui.sats Rgb/Hsv kayitlari);
     widgets.dats set_bg_hsv: h, s, v = set_hue_frac / set_sv_s / set_sv_v (BU dosya) ya da mevcut bg_h/s/v
       (tumevarim) -> hsv_to_rgb (k.hsv_to_rgb; ui.sats Rgb/Hsv kayitlari);
     widgets.dats set_bg_hex: rgb = rgb_of_hex (BU dosya); h, s, v = rgb_to_hsv(rgb) (k.rgb_to_hsv) ya da mevcut deger.
   Bu dosya zincirin kanitsiz iki halkasini kapatir; degismez "alti alan [0, 1], NaN yok" boylece her yazicida korunur
   (tumevarim; yazici listesi yukarida, kod okumasi). */
#include "proof.h"
#include "ui_state_dats.c"

float ui_set_hue_frac(int, int);
float ui_set_sv_s(int, int);
float ui_set_sv_v(int, int);

#define UNIT01(c) ((c) >= 0.0f && (c) <= 1.0f)

/* rgb_of_hex: her HexVal (0 .. 0xFFFFFF) -> uc bilesen [0, 1] (bayt / 255), NaN yok. */
void p_bg_rgb_of_hex(void) {
  int v = nondet_int();
  MP_ASSUME_TYPE(v >= 0 && v <= 16777215); /* HexVal */
  __typeof__(ui_rgb_of_hex(0)) c = ui_rgb_of_hex(v);
  MP_CHECK(UNIT01(c.atslab__r) && UNIT01(c.atslab__g) && UNIT01(c.atslab__b), "rgb_of_hex [0, 1]");
  MP_END();
}

/* set_hue_frac / set_sv_s / set_sv_v (layout.dats): her ScreenPos imlec, her ScreenExtent pencere -> [0, 1], NaN yok. */
void p_bg_hsv_drag(void) {
  int m = nondet_int(), w = nondet_int();
  MP_ASSUME_TYPE(m >= -65535 && m <= 65535 && w >= 0 && w <= 65535); /* ScreenPos, ScreenExtent */
  MP_CHECK(UNIT01(ui_set_hue_frac(m, w)), "set_hue_frac [0, 1]");
  MP_CHECK(UNIT01(ui_set_sv_s(m, w)), "set_sv_s [0, 1]");
  MP_CHECK(UNIT01(ui_set_sv_v(m, w)), "set_sv_v [0, 1]");
  MP_END();
}
