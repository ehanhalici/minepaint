/* tests/proofs/checked_int.c
   src/sys/bounded_int.hats kanitli ilkellerinin baglandigi prelude C islevleri (`atspre_g0int_*_int32`, uretilen
   birimin prelude'undan; ozel C on eki yok): bounded_int.hats baglama imzasindaki on kosul
   altinda (sonuc matematiksel olarak [INT_MIN, INT_MAX] icinde; bolme/kalanda bolunen >= 0, bolen > 0) C govdesinde
   isaretli tasma ve sifira bolme yoktur (--signed-overflow-check, --div-by-zero-check) ve sonuc matematiksel sonuctur
   (ATS statik `i / j` dogal/pozitif icin taban bolmedir). Girdiler: tum int ciftleri. lint/llint icin kanitli ilkel
   yoktur (bounded_int.hats yalniz int32'dir). */
#include "proof.h"
#include "sys_nzfloat_dats.c" /* prelude C islevlerini (pats_ccomp.h) uretilen birimle getirir */

void p_add(void) {
  int x = nondet_int(), y = nondet_int();
  long long m = (long long)x + y;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(atspre_g0int_add_int32(x, y) == m, "add == x + y");
  MP_END();
}
void p_sub(void) {
  int x = nondet_int(), y = nondet_int();
  long long m = (long long)x - y;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(atspre_g0int_sub_int32(x, y) == m, "sub == x - y");
  MP_END();
}
void p_mul(void) {
  int x = nondet_int(), y = nondet_int();
  long long m = (long long)x * y;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(atspre_g0int_mul_int32(x, y) == m, "mul == x * y");
  MP_END();
}
void p_neg(void) {
  int x = nondet_int();
  long long m = -(long long)x;
  MP_ASSUME_TYPE(m >= INT_MIN && m <= INT_MAX);
  MP_CHECK(atspre_g0int_neg_int32(x) == m, "neg == -x");
  MP_END();
}
void p_div(void) {
  int x = nondet_int(), y = nondet_int();
  MP_ASSUME_TYPE(x >= 0 && y > 0);
  int q = atspre_g0int_div_int32(x, y);
  long long r = (long long)x - (long long)q * y;
  MP_CHECK(0 <= r && r < y, "div == floor(x / y)");
  MP_END();
}
void p_nmod(void) {
  int x = nondet_int(), y = nondet_int();
  MP_ASSUME_TYPE(x >= 0 && y > 0);
  int r = atspre_g0int_nmod_int32(x, y);
  MP_CHECK(0 <= r && r < y, "nmod in [0, y)");
  /* ATS imzasi yalniz [r:nat | r < j] iddia eder (bounded_int.sats bounded_nmod); deger C `%` anlamidir. */
  MP_END();
}
