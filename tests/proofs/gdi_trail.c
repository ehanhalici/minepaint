/* tests/proofs/gdi_trail.c: Win32 + CPU gonderiminin log izi (src/surf_cpu_win32/gdi_pure.dats), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include "surf_cpu_win32_gdi_pure_dats.c"

enum { IDLE, DONE, NODC, SHORT, DCKEPT }; /* gdi_pure.sats SendFate sirasi */
#define F(k) TAG(k)

/* Log izi: keyfi iz, keyfi iki sonuc. */
void p_gdi_trail(void) {
  __typeof__(gdi_trail_new()) t = gdi_trail_new();
  MP_CHECK(!gdi_trail_due(t), "yeni iz loglanmaz");
  int k0 = nondet_int(), k1 = nondet_int(), k2 = nondet_int();
  __CPROVER_assume(0 <= k0 && k0 <= 4 && 0 <= k1 && k1 <= 4 && 0 <= k2 && k2 <= 4);
  t.atslab__last = F(k0), t.atslab__told = nondet_bool();
  __typeof__(t) u = gdi_trail_next(t, F(k1));
  _Bool err = k1 >= NODC;
  if (k1 == IDLE) MP_CHECK(u.atslab__last == t.atslab__last && u.atslab__told == t.atslab__told, "bos kare izi degistirmez");
  if (k1 == DONE) MP_CHECK(!gdi_trail_due(u) && !u.atslab__told, "basari izi temizler");
  if (err) MP_CHECK(gdi_trail_due(u) == !t.atslab__told && u.atslab__last == F(k1), "hata: bu ariza loglanmadiysa loglanir");
  __typeof__(t) v = gdi_trail_told(u);
  MP_CHECK(!gdi_trail_due(v), "loglanan iz bir daha loglanmaz");
  if (k2 != DONE) MP_CHECK(!gdi_trail_due(gdi_trail_next(v, F(k2))), "ariza surerken ikinci satir yok");
  if (gdi_trail_due(u)) MP_CHECK(((const char *)gdi_fate_line(u.atslab__last))[0] == '{', "loglanan her sonucun satiri vardir");
  MP_END();
}
