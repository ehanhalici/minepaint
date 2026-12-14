/* tests/proofs/gen_class_fmath.c -- URETILDI, ELLE DUZENLEMEYIN.
   Uretici: scripts/gen_class_harness.py; kaynak src/sys/fmath.sats sha256 fd5623328eb09ce7cb700e6a4eeb0d72b4a86d4747d7ae09cbc6d6a3e345cc77.
   Sinifli float donduren her kurucu icin: argumanlar yalniz imzadaki tip degismeziyle (MP_ASSUME_TYPE)
   kisitli belirlenimsiz degerler, sonuc imzadaki donus sinifinin degismezini saglar (MP_CHECK). Ek
   ozellikler elle yazilmis kosumlardadir (nzfloat.c, fmath_exact.c). Yeniden uret:
   python3 scripts/gen_class_harness.py (scripts/check_proof_coverage.py K004 bayatligi reddeder). */
#include "proof.h"
#include "sys_fmath_dats.c"

/* fun powf_unit(b: UnitF, e: UnitF):<> UnitF */
void g_powf_unit(void) {
  float a_b = nondet_float();
  float a_e = nondet_float();
  MP_ASSUME_TYPE(inv_unit(a_b)); /* b: UnitF */
  MP_ASSUME_TYPE(inv_unit(a_e)); /* e: UnitF */
  __typeof__(S_powf_unit(a_b, a_e)) r = S_powf_unit(a_b, a_e);
  MP_CHECK(inv_unit(r), "powf_unit: sonuc UnitF (imzadan)");
  MP_END();
}
