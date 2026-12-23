/* tests/proofs/xi2parse.c: win_x11/xi2_pure.dats sinir ayristiricilari (uretilen C; ext#xi2_card16_try / xi2_mask_len_try).
   Her int girdide UB yok; Card16Verdict kurucu etiketleri bildirim sirasindadir (Ok=0, Negative=1, TooLarge=2;
   pats_ccomp_instrset.h ATSCKpat_con0). */
#include "proof.h"
#include "win_x11_xi2_pure_dats.c"

void p_xi2_card16_try(void) {
  int i = nondet_int();
  __typeof__(xi2_card16_try(0)) r = xi2_card16_try(i);
  size_t tag = (size_t)r.atslab__0;
  MP_CHECK(tag == (i < 0 ? 1u : i <= 65535 ? 0u : 2u), "xi2_card16_try: sonuc <-> aralik (Negative / Ok / TooLarge)");
  MP_CHECK(tag == 0 ? r.atslab__1 == i : r.atslab__1 == 0, "xi2_card16_try: Ok'ta i, retlerde 0");
  MP_CHECK(r.atslab__1 >= 0 && r.atslab__1 <= 65535, "xi2_card16_try: deger [0, 65535]");
  MP_END();
}
void p_xi2_mask_len_try(void) {
  int i = nondet_int();
  __typeof__(xi2_mask_len_try(0)) r = xi2_mask_len_try(i);
  int in = i >= 0 && i <= 262140;
  MP_CHECK((r.atslab__0 ? 1 : 0) == in, "xi2_mask_len_try: kabul <-> 0 <= i <= 262140");
  MP_CHECK(in ? r.atslab__1 == i : r.atslab__1 == 0, "xi2_mask_len_try: kabulde i, retde 0");
  MP_CHECK(r.atslab__1 >= 0 && r.atslab__1 <= 262140, "xi2_mask_len_try: deger [0, XI2_MASK_LEN_MAX]");
  MP_END();
}
