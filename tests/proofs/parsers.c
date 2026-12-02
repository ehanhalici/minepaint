/* tests/proofs/parsers.c: dis degeri BIR kez aralik tipine ayristiran saf ayristiricilar (P3), patsopt'un URETTIGI C
   uzerinde. Sozlesme (her biri): her int girdide UB yok (varsayilan CBMC denetimleri), kabul <-> girdi aralikta, kabulde
   deger girdinin kendisi (tipin araligi icinde), retde deger 0. Girdi tipinde kisit yoktur (ham C int): yalniz ix_try'in
   n: pos (ATS tipi {n:pos}) varsayilir.
   Birim: src/ui/layout.dats (arena.hats ix_try/nat_try yerel islevleri). Sablon ornekleri screen_extent_try /
   screen_pos_try / wheel_step_try: tests/proofs/bounded.c (canvas/canvas.dats C'si); xi2_*: xi2parse.c. */
#include "proof.h"
#include "ui_layout_dats.c"

typedef __typeof__(L_ui_layout__ix_try(0, 1)) tup;

void p_ix_try(void) {
  int i = nondet_int(), n = nondet_int();
  MP_ASSUME_TYPE(n > 0);
  tup r = L_ui_layout__ix_try(i, n);
  int in = i >= 0 && i < n;
  MP_CHECK((r.atslab__0 ? 1 : 0) == in, "ix_try: kabul <-> 0 <= i < n");
  MP_CHECK(in ? r.atslab__1 == i : r.atslab__1 == 0, "ix_try: kabulde i, retde 0");
  MP_CHECK(r.atslab__1 >= 0 && r.atslab__1 < n, "ix_try: deger [0, n)");
  MP_END();
}
void p_nat_try(void) {
  int i = nondet_int();
  tup r = L_ui_layout__nat_try(i);
  MP_CHECK((r.atslab__0 ? 1 : 0) == (i >= 0), "nat_try: kabul <-> i >= 0");
  MP_CHECK(i >= 0 ? r.atslab__1 == i : r.atslab__1 == 0, "nat_try: kabulde i, retde 0");
  MP_CHECK(r.atslab__1 >= 0, "nat_try: deger nat");
  MP_END();
}
