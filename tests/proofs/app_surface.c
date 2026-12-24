/* tests/proofs/app_surface.c: cizim yuzeyi gidince uygulamanin durmasi (window/step_pure.dats app_surface, app_continues), patsopt'un
   URETTIGI C uzerinde. Model keyfi baytlardir; yalniz AppPhase'in iki kurucusu varsayilir (tip). Ozellik: yuzey gittiyse uygulama
   surmez ve bir daha surdurulemez; yuzey yasiyorsa modelin HICBIR bayti degismez; giden yuzey de yalniz phase'i yazar. */
#include "proof.h"
#include "window_step_pure_dats.c"

typedef R_window_step_pure__win_w__stroke_last model_t;

void p_app_surface(void) {
  model_t m, e;
  _Bool gone = nondet_bool(), again = nondet_bool();
  size_t i = nondet_size_t();
  MP_ASSUME_TYPE(m.atslab__phase == TAG(0) || m.atslab__phase == TAG(1)); /* PhaseRunning, PhaseQuit */
  __CPROVER_assume(i < sizeof m);                                          /* keyfi bayt */
  e = m;
  _Bool ran = app_continues(&m) != 0;
  MP_CHECK(ran == (e.atslab__phase == TAG(0)), "suren uygulama PhaseRunning'dedir");
  app_surface(&m, TAG(gone ? 1 : 0));
  if (gone) e.atslab__phase = TAG(1);
  MP_CHECK(((const unsigned char *)&m)[i] == ((const unsigned char *)&e)[i], "yalniz phase, yalniz yuzey gidince");
  MP_CHECK((app_continues(&m) != 0) == (ran && !gone), "yuzey gidince uygulama durur");
  app_surface(&m, TAG(again ? 1 : 0));
  MP_CHECK(!gone || app_continues(&m) == 0, "duran uygulama yeniden surmez");
  MP_END();
}
