/* tests/proofs/wl_scale.c: Wayland olcegi ve konum donusumu (win_wl/scale_pure.dats), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include "win_wl_scale_pure_dats.c"

#define PX 65535
static _Bool ext(int v) { return v >= 0 && v <= PX; }

/* 1/120 olcek ve wl_output.scale: butun 2^64 girdi. */
void p_wl_scale_pick(void) {
  unsigned f = nondet_uint();
  int o = nondet_int();
  __typeof__(wl_scale_pick(f, o)) c = wl_scale_pick(f, o);
  uint64_t s = f > 0 ? f : (o >= 1 && o <= 100) ? (uint64_t)o * 120 : 120, q4 = (s + 15) / 30;
  _Bool ok = q4 >= 4 && q4 <= 12;
  MP_CHECK((c.atslab__ok != 0) == ok && c.atslab__q == (ok ? (int)q4 : 4), "q = yarim yukari (s / 30), aralik disi ret ve q = 4");
  MP_END();
}

/* Boyut donusumu: her q ve her mantiksal boy l icin log_len (phys_len l) = l; ikisi de [0, 65535]. */
void p_wl_scale_round(void) {
  int l = nondet_int(), q4 = nondet_int();
  MP_ASSUME_TYPE(ext(l) && 4 <= q4 && q4 <= 12);
  int p = wl_phys_len(l, q4), b = wl_log_len(l, q4);
  MP_CHECK(ext(p) && ext(b), "araliklar");
  if (((int64_t)l * q4 + 2) / 4 <= PX) {
    MP_CHECK(p == ((int64_t)l * q4 + 2) / 4, "fiziksel = yarim yukari (l q / 4)");
    MP_CHECK(wl_log_len(p, q4) == l, "log_len (phys_len l) = l");
  } else {
    MP_CHECK(p == 0, "tasan boy bilinmiyor sayilir");
  }
  MP_END();
}

/* 24.8 konum: butun 2^32 deger, her q. */
void p_wl_phys_pos(void) {
  int v = nondet_int(), q4 = nondet_int();
  MP_ASSUME_TYPE(4 <= q4 && q4 <= 12);
  __typeof__(wl_phys_pos(v, q4)) r = wl_phys_pos(v, q4);
  int64_t t = (int64_t)v * q4, p = t >= 0 ? t / 1024 : -((-t + 1023) / 1024);
  _Bool ok = v >= -16776960 && v <= 16776960 && p >= -PX && p <= PX;
  MP_CHECK((r.atslab__0 != 0) == ok, "aralik disi konum ret");
  if (ok) MP_CHECK(r.atslab__1 == p, "konum = floor (v q / 1024)");
  MP_END();
}
