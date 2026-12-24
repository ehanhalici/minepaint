/* tests/proofs/save_request.c: program surerken ayar kaydi istegi (window/step_pure.dats on_client_message, app_take_save), patsopt'un
   URETTIGI C uzerinde. Model keyfi baytlardir; yalniz SaveAsk ve ClientMsg'in kuruculari varsayilir (tip). Ozellik: ClientSave yalniz
   istegi yazar (program surer); istek tam bir kez okunur; kapatma yalniz phase'i yazar; oteki ileti hicbir bayti degistirmez. */
#include "proof.h"
#include "window_step_pure_dats.c"

typedef R_window_step_pure__win_w__stroke_last model_t;
enum { ClientClose, ClientOtherMsg, ClientSave };

void p_save_request(void) {
  model_t m, e;
  int c = nondet_int();
  size_t i = nondet_size_t();
  MP_ASSUME_TYPE(c >= ClientClose && c <= ClientSave);
  MP_ASSUME_TYPE(m.atslab__save == TAG(0) || m.atslab__save == TAG(1)); /* SaveIdle, SaveNow */
  __CPROVER_assume(i < sizeof m);                                       /* keyfi bayt */
  e = m;
  L_window_step_pure__on_client_message(&m, TAG(c));
  if (c == ClientClose) e.atslab__phase = TAG(1);
  if (c == ClientSave) e.atslab__save = TAG(1);
  MP_CHECK(((const unsigned char *)&m)[i] == ((const unsigned char *)&e)[i], "ileti yalniz kendi alanini yazar");
  _Bool asked = e.atslab__save == TAG(1);
  MP_CHECK((app_take_save(&m) == TAG(1)) == asked, "istek kaybolmaz ve uydurulmaz");
  e.atslab__save = TAG(0);
  MP_CHECK(((const unsigned char *)&m)[i] == ((const unsigned char *)&e)[i], "okunan istek duser, baska bayt degismez");
  MP_CHECK(app_take_save(&m) == TAG(0), "istek basina bir kayit");
  MP_END();
}
