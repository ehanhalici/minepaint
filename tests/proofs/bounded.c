/* tests/proofs/bounded.c: sys/bounded_int.hats sinir ayristiricilarinin (screen_extent_try, screen_pos_try,
   wheel_step_try) canvas/canvas.dats'ta orneklenen C'si (sablon ornekleri `__inst<k>`: k. ornek; her ornek ayri
   ispatlanir). Sozlesme: her int girdide UB yok, kabul <-> girdi aralikta, kabulde deger girdinin kendisi, retde 0. */
#include "proof.h"
#include "canvas_canvas_dats.c"

typedef __typeof__(S_wheel_step_try__inst1(0)) tup;

#define RANGE_PROOF(fn, k, lo, hi)                                                                    \
  void p_##fn##_inst##k(void) {                                                                      \
    int i = nondet_int();                                                                           \
    tup r = S_##fn##__inst##k(i);                                                                   \
    int in = i >= (lo) && i <= (hi);                                                                \
    MP_CHECK((r.atslab__0 ? 1 : 0) == in, #fn ": kabul <-> aralikta");                              \
    MP_CHECK(in ? r.atslab__1 == i : r.atslab__1 == 0, #fn ": kabulde i, retde 0");                 \
    MP_CHECK(r.atslab__1 >= (lo) && r.atslab__1 <= (hi), #fn ": deger tipin araliginda");           \
    MP_END();                                                                                       \
  }
RANGE_PROOF(screen_extent_try, 1, 0, 65535) /* ScreenExtent: [0, SCREEN_PX_MAX] */
RANGE_PROOF(screen_extent_try, 2, 0, 65535)
RANGE_PROOF(screen_pos_try, 1, -65535, 65535) /* ScreenPos */
RANGE_PROOF(screen_pos_try, 2, -65535, 65535)
RANGE_PROOF(wheel_step_try, 1, -1, 1) /* WheelStep */
