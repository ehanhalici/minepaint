/* tests/proofs/wl_slots.c: Wayland ekran tamponlarinin secimi ve eksik bolgeleri (surf_cpu_wl/slots_pure.dats), patsopt'un
   URETTIGI C uzerinde. Dikdortgen birlesimi gfx_cpu/frame_pure.dats'in kendi C'sidir. */
#include "proof.h"
#include "surf_cpu_wl_slots_pure_dats.c"

enum { UseEmpty, UseReady, UseHeld, UseOld, UseOldHeld };
#define TAG(p) ((int)(intptr_t)(p))
typedef __typeof__(wl_clip_full(*(R_surf_cpu_wl_slots_pure__1__2 *)0)) Clip;
#define SIDE 8192
static _Bool wf(Clip c) {
  return 0 <= c.atslab__x0 && c.atslab__x0 <= c.atslab__x1 && c.atslab__x1 <= SIDE && 0 <= c.atslab__y0 && c.atslab__y0 <= c.atslab__y1 && c.atslab__y1 <= SIDE;
}
static _Bool in(Clip c, int x, int y) { return c.atslab__x0 <= x && x < c.atslab__x1 && c.atslab__y0 <= y && y < c.atslab__y1; }
#define IND(d) ((d).atslab__x0 <= x && x < (d).atslab__x1 && (d).atslab__y0 <= y && y < (d).atslab__y1)

/* Yer secimi: butun 5^4 durum. */
void p_wl_slot_pick(void) {
  void *u[4];
  int s[4], ready = 4, empty = 4, held = 0;
  for (int k = 3; k >= 0; k--) {
    s[k] = nondet_int();
    MP_ASSUME_TYPE(UseEmpty <= s[k] && s[k] <= UseOldHeld);
    u[k] = (void *)(intptr_t)s[k];
    if (s[k] == UseReady) ready = k;
    if (s[k] == UseEmpty) empty = k;
    if (s[k] == UseHeld) held++;
  }
  int r = wl_slot_ready(u), m = wl_slot_to_make(u);
  MP_CHECK(r == ready && (wl_slot_real(r) != 0) == (ready < 4), "yazilan yer ilk hazir yerdir: dogru boyda ve bilesimcide degil");
  MP_CHECK(m == (ready == 4 && held < 2 ? empty : 4), "tampon yalniz hazir yer yokken ve dogru boyda ikiden azken, bos yere acilir");
  _Bool here = nondet_bool(), same = nondet_bool(), busy = nondet_bool();
  int c = TAG(wl_slot_use(here, same, busy));
  MP_CHECK(c == (!here ? UseEmpty : same ? (busy ? UseHeld : UseReady) : (busy ? UseOldHeld : UseOld)), "yerin durumu");
  MP_END();
}

/* Kare adimi, KEYFI bir (x, y) pikseli icin tumevarim. Degismez: tamponun pikseli goruntununkinden farkliysa piksel tamponun
   eksigindedir; ekrandaki piksel goruntununkinden farkliysa borctadir. Adim: goruntu yalniz a u b icinde degisir (scene_send). */
void p_wl_missing(void) {
  R_surf_cpu_wl_slots_pure__1__2 d;
  int x = nondet_int(), y = nondet_int(), w = nondet_int(), h = nondet_int();
  MP_ASSUME_TYPE(1 <= w && w <= SIDE && 1 <= h && h <= SIDE);
  d.atslab__1 = w, d.atslab__2 = h;
  __CPROVER_assume(0 <= x && x < w && 0 <= y && y < h);
  Clip c, a, b, owed;
  MP_ASSUME_TYPE(wf(c) && wf(a) && wf(b) && wf(owed));
  _Bool stale = nondet_bool(), shown_old = nondet_bool(), changed = nondet_bool();
  __CPROVER_assume(!stale || in(c, x, y));             /* tumevarim varsayimi: tampon */
  __CPROVER_assume(!shown_old || in(owed, x, y));      /* tumevarim varsayimi: ekran */
  __CPROVER_assume(!changed || in(a, x, y) || in(b, x, y)); /* scene_send sozlesmesi */
  /* Yazilmayan tampon */
  Clip o = wl_slot_missing(c, a, b, 0);
  MP_CHECK(wf(o) && (!(stale || changed) || in(o, x, y)), "yazilmayan tamponun eksigi degisen her pikseli kapsar");
  /* Yazilan tampon: c, a, b goruntuden kopyalandi (rect_copy: wl.rect_copy) */
  _Bool copied = in(c, x, y) || in(a, x, y) || in(b, x, y), stale2 = copied ? 0 : (stale || changed);
  Clip t = wl_slot_missing(c, a, b, 1);
  MP_CHECK(!stale2 && !in(t, x, y), "yazilan tampon goruntunun kendisidir ve eksigi bostur");
  /* Ekran */
  __typeof__(wl_frame_dmg(owed, a, b, d)) g = wl_frame_dmg(owed, a, b, d);
  MP_CHECK(!(shown_old || changed) || IND(g.atslab__p) || IND(g.atslab__q), "bildirilen hasar ekrandan farkli her pikseli kapsar");
#define INSIDE(r) (0 <= (r).atslab__x0 && (r).atslab__x0 <= (r).atslab__x1 && (r).atslab__x1 <= w && 0 <= (r).atslab__y0 && (r).atslab__y0 <= (r).atslab__y1 && (r).atslab__y1 <= h)
  MP_CHECK(INSIDE(g.atslab__p) && INSIDE(g.atslab__q), "hasar goruntunun icinde");
  Clip n = wl_owed_next(owed, a, b, 0), z = wl_owed_next(owed, a, b, 1);
  MP_CHECK(wf(n) && (!(shown_old || changed) || in(n, x, y)), "gonderilemeyen kare borctadir");
  MP_CHECK(!in(z, x, y), "gonderilen kareden sonra borc yoktur");
  MP_CHECK(wl_send_due(owed, a, b, 0) || !(shown_old || changed), "atlanan karede ekranda eksik piksel yoktur");
  MP_CHECK(wl_send_due(owed, a, b, 1), "bekleyen configure her zaman kare ister");
  Clip f = wl_clip_full(d);
  MP_CHECK(wf(f) && in(f, x, y), "yeni tamponun eksigi butun goruntudur");
  MP_END();
}
