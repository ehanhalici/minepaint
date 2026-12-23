/* tests/proofs/wl_evq.c: olay kuyrugunun dizi erisimi (win_wl/evq_pure.dats), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include "win_wl_evq_pure_dats.c"

#define CAP 512
typedef __typeof__(wl_ev_at(0, 0)) Ev;

static int same(const Ev *a, const Ev *b) {
  return a->atslab__inp.atslab__kind == b->atslab__inp.atslab__kind && a->atslab__inp.atslab__x == b->atslab__inp.atslab__x
         && a->atslab__inp.atslab__y == b->atslab__inp.atslab__y && a->atslab__inp.atslab__w == b->atslab__inp.atslab__w
         && a->atslab__inp.atslab__h == b->atslab__inp.atslab__h && a->atslab__inp.atslab__button == b->atslab__inp.atslab__button
         && a->atslab__inp.atslab__key == b->atslab__inp.atslab__key && a->atslab__inp.atslab__ch == b->atslab__inp.atslab__ch
         && a->atslab__inp.atslab__key_time == b->atslab__inp.atslab__key_time && a->atslab__tip == b->atslab__tip && a->atslab__pen == b->atslab__pen;
}

/* ev_push yalniz n. yeri yazar, ev_at onu aynen verir. */
void p_wl_evq(void) {
  Ev q[CAP], ev;
  int n = nondet_int(), k = nondet_int();
  MP_ASSUME_TYPE(0 <= n && n < CAP && 0 <= k && k < CAP);
  Ev before = wl_ev_at(q, k);
  MP_CHECK(wl_ev_push(q, n, ev) == n + 1, "donus n + 1");
  Ev after = wl_ev_at(q, k);
  MP_CHECK(same(&after, k == n ? &ev : &before), "yalniz n. yer degisir");
  MP_END();
}
