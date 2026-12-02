/* tests/proofs/selftest.c: kapinin BASARISIZ olabildigini kanitlayan bilerek yanlis ozellikler (run.sh oz-sinamasi).
   Her biri gercek bir hata sinifini temsil eder; CBMC bunlari raporlamazsa kapi kirmizidir. */
#include "proof.h"
#include "sys_nzfloat_dats.c"

/* Tip disi literal (FL_0, n = 0): posf_floor(x, 0) x = -1 icin 0 doner, NzF(1) degildir. */
void p_false_post(void) {
  float x = nondet_float();
  MP_CHECK(inv_pos(S_posf_floor(x, TAG(TAG_FL_0))), "YANLIS: posf_floor(x, FL_0) NzF(1)");
}

/* Korumasiz float->int: NaN/sonsuz/aralik disi x icin C'de tanimsiz. */
void p_bad_conversion(void) {
  float x = nondet_float();
  int k = (int)x;
  MP_CHECK(k == k, "donusum");
}

/* 10 turlu dongu --unwind 3 ile acilamaz: unwinding assertion BASARISIZ olmali. */
void p_short_unwind(void) {
  int s = 0;
  for (int i = 0; i < 10; i++) s += i;
  MP_CHECK(s == 45, "toplam");
}

/* Celiskili varsayim: govde sonu erisilemez; bosluk denetimi bunu yakalamali. */
void p_vacuous(void) {
  float x = nondet_float();
  MP_ASSUME_TYPE(x < 0.0f && x > 1.0f);
  MP_CHECK(0, "bos varsayim altinda her sey 'ispatlanir'");
  MP_END();
}
