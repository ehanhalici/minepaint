/* tests/proofs/dock_surface.c: boyutu degisen yuzey ve dock kopyasi (window/step_pure.dats on_configure, app_presented), patsopt'un
   URETTIGI C uzerinde. Model keyfi baytlardir; yalniz SurfaceAge'in iki kurucusu varsayilir (tip). widgets_dock_drop ayri birimdir
   (dock_plan.c), burada yalniz sayilir. Ozellik: genislik ya da yukseklik degistiyse, ve yalniz o zaman, yuzey SurfaceResized olur;
   kare sunulunca SurfaceSettled'dir ve kopya tam o durumda atilir; modelin baska hicbir bayti degismez. */
#include "proof.h"
#include "window_step_pure_dats.c"

typedef R_window_step_pure__win_w__stroke_last model_t;
static int drops;
atsvoid_t0ype widgets_dock_drop(atstype_ref u) { (void)u; drops++; }

void p_dock_surface(void) {
  model_t m, e;
  int w = nondet_int(), h = nondet_int();
  char ui;
  size_t i = nondet_size_t();
  MP_ASSUME_TYPE(m.atslab__surface == TAG(0) || m.atslab__surface == TAG(1)); /* SurfaceResized, SurfaceSettled */
  __CPROVER_assume(i < sizeof m);                                              /* keyfi bayt */
  e = m;
  _Bool moved = w != e.atslab__win_w || h != e.atslab__win_h;
  L_window_step_pure__on_configure(&m, w, h);
  if (moved) e.atslab__surface = TAG(0);
  e.atslab__win_w = w;
  e.atslab__win_h = h;
  MP_CHECK(((const unsigned char *)&m)[i] == ((const unsigned char *)&e)[i], "boyut yazilir; yuzey yalniz boyut degisince SurfaceResized");
  _Bool resized = e.atslab__surface == TAG(0);
  app_presented(&m, &ui);
  e.atslab__surface = TAG(1);
  MP_CHECK(((const unsigned char *)&m)[i] == ((const unsigned char *)&e)[i], "sunulan yuzey SurfaceSettled; baska bayt degismez");
  MP_CHECK(drops == (resized ? 1 : 0), "kopya yalniz boyutu degisen yuzeyde atilir");
  app_presented(&m, &ui);
  MP_CHECK(drops == (resized ? 1 : 0), "ikinci sunma kopyayi atmaz");
  MP_END();
}
