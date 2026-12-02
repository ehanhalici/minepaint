/* tests/proofs/checked_int.c
   src/sys/checked_int.cats kanitli ilkelleri (mp_proved_*_int): sys/bounded_int.hats baglama imzasindaki on kosul
   altinda (sonuc matematiksel olarak [INT_MIN, INT_MAX] icinde; bolme/kalanda bolunen >= 0, bolen > 0) C govdesinde
   isaretli tasma ve sifira bolme yoktur (--signed-overflow-check, --div-by-zero-check) ve sonuc matematiksel sonuctur
   (ATS statik `i / j` dogal/pozitif icin taban bolmedir). Girdiler: tum int ciftleri. lint/llint icin kanitli ilkel
   yoktur (prelude islemleri tanimsiz simgelere yonlenir; baglanamaz). */
#include "proof.h"
#include "sys_nzfloat_dats.c" /* checked_int.cats'i uygulamadaki gibi uretilen birimin prelude'u olarak getirir */

void p_add(void) {
  int x = nondet_int(), y = nondet_int();
  long long m = (long long)x + y;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(mp_proved_add_int(x, y) == m, "add == x + y");
  MP_END();
}
void p_sub(void) {
  int x = nondet_int(), y = nondet_int();
  long long m = (long long)x - y;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(mp_proved_sub_int(x, y) == m, "sub == x - y");
  MP_END();
}
void p_mul(void) {
  int x = nondet_int(), y = nondet_int();
  long long m = (long long)x * y;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(mp_proved_mul_int(x, y) == m, "mul == x * y");
  MP_END();
}
void p_neg(void) {
  int x = nondet_int();
  long long m = -(long long)x;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(mp_proved_neg_int(x) == m, "neg == -x");
  MP_END();
}
void p_div(void) {
  int x = nondet_int(), y = nondet_int();
  MP_ASSUME_TYPE(x >= 0 && y > 0);
  int q = mp_proved_div_int(x, y);
  long long r = (long long)x - (long long)q * y;
  MP_CHECK(0 <= r && r < y, "div == floor(x / y)");
  MP_END();
}
void p_nmod(void) {
  int x = nondet_int(), y = nondet_int();
  MP_ASSUME_TYPE(x >= 0 && y > 0);
  int r = mp_proved_nmod_int(x, y);
  MP_CHECK(0 <= r && r < y, "nmod in [0, y)");
  /* ATS imzasi yalniz [r:nat | r < j] iddia eder (bounded_int.sats bounded_nmod); deger C `%` anlamidir. */
  MP_END();
}
