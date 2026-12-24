/* tests/proofs/dock_plan.c: dock kopyasinin karari (ui/widgets.dats widgets_dock_plan, widgets_dock_drop), patsopt'un URETTIGI C
   uzerinde. UiState ve yerlesim keyfi baytlardir. Ozellik: boyutu yeni degismis yuzeyde karar DockDirect'tir (kopya ne alinir ne
   kullanilir); atilan kopya, yeniden kurulana dek hicbir yerlesimde kullanilmaz; atma yalniz dock_ready'yi yazar. */
#include "proof.h"
#include "ui_widgets_dats.c"

typedef R_ui_widgets__edge_hover_time__dock_ready UI;
typedef __typeof__(widgets_dock_plan(TAG(0), (R_ui_widgets__log__phys){0}, (void *)0)) PLAN;

void p_dock_plan(void) {
  static UI u, e;
  UI any;
  R_ui_widgets__log__phys g;
  size_t i = nondet_size_t();
  __CPROVER_assume(i < sizeof u); /* keyfi bayt */
  u = any;
  e = u;
  PLAN p = widgets_dock_plan(TAG(0), g, &u); /* SurfaceResized */
  MP_CHECK(p.atslab__cache == TAG(0), "boyutu yeni degismis yuzey: DockDirect");
  widgets_dock_drop(&u);
  e.atslab__dock_ready = atsbool_false;
  MP_CHECK(((const unsigned char *)&u)[i] == ((const unsigned char *)&e)[i], "yalniz dock_ready yazilir");
  p = widgets_dock_plan(TAG(1), g, &u); /* SurfaceSettled */
  MP_CHECK(p.atslab__cache == TAG(0) || p.atslab__cache == TAG(1), "atilan kopya: DockDirect ya da DockCreate");
  MP_END();
}
