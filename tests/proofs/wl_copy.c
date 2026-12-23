/* tests/proofs/wl_copy.c: goruntuden ekran tamponuna kopya (gfx_cpu/frame_pure.dats rect_copy), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include "gfx_cpu_frame_pure_dats.c"

#ifndef COPY_N
#define COPY_N 3
#endif
typedef union { __typeof__(*(R_gfx_cpu_frame_pure__xb__xx *)0) p; uint32_t w; } Px;

/* Keyfi goruntu, keyfi hedef, keyfi dikdortgen (goruntunun disina tasan dahil): her piksel ya kaynaktan ya eski halinde. */
void p_wl_rect_copy(void) {
  int w = nondet_int(), h = nondet_int(), i = nondet_int();
  MP_ASSUME_TYPE(1 <= w && w <= COPY_N && 1 <= h && h <= COPY_N);
  Px dst[COPY_N * COPY_N], src[COPY_N * COPY_N], was[COPY_N * COPY_N];
  __CPROVER_assume(0 <= i && i < w * h);
  was[i] = dst[i];
  uint32_t s = src[i].w;
  R_gfx_cpu_frame_pure__1__2 d;
  d.atslab__1 = w, d.atslab__2 = h;
  R_gfx_cpu_frame_pure__x0__y1 c;
  MP_ASSUME_TYPE(0 <= c.atslab__x0 && c.atslab__x0 <= c.atslab__x1 && c.atslab__x1 <= 8192 && 0 <= c.atslab__y0 && c.atslab__y0 <= c.atslab__y1 && c.atslab__y1 <= 8192);
  S_rect_copy(dst, src, d, c);
  int x = i % w, y = i / w;
  _Bool in = c.atslab__x0 <= x && x < c.atslab__x1 && c.atslab__y0 <= y && y < c.atslab__y1;
  MP_CHECK(dst[i].w == (in ? s : was[i].w), "dikdortgenin icindeki her piksel kaynaktan, disindaki degismez");
  MP_CHECK(src[i].w == s, "kaynak degismez");
  MP_END();
}
