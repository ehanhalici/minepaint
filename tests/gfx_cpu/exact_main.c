/* tests/gfx_cpu/exact_main.c: iki kucuk ayrik uzayin TAM SAYIMI. Uretilen C'deki GERCEK yerel islevler cagrilir (adlar:
   tests/proofs/gen_names.py); -D MP_UNIT_FRAME / MP_UNIT_EDGE ile birer birim girer.

   weights (onto_row): dort komsu teksel ayni ise sonuc, her (wx, wy) agirliginda o tekselin agirliksiz bindirmesidir.
     Bir kanalin yolu yalniz kendi degeri ve agirliklarla belirlenir (mid_lerp kanallari ayri ayri toplar) ve hedefe
     yalniz yuvarlanmis kanal girer (onto_ch): 256 kanal degeri x 256 wx x 257 wy BUTUN uzaydir. Hedef 0 iken
     cikti, yuvarlanmis kanalin kendisidir ve c olmalidir.
   edge: dogrulugu TIPTEDIR (src/gfx_cpu/edge_pure.sats); buradaki sinama uretilen C'nin de onu verdigini gosterir.
     col_search: her esik 0 <= t <= hi <= IMAGE_SIDE. edge_col: 32 milyon rastgele kenar, satir ve aralik (yarisi merkezden
     gecen kose, sinir degerleri dahil), sinirin iki yani 128 bit carpimla yeniden hesaplanir;
     area2 ayni koselerde 128 bit tamsayi sonuca esittir.
   dirty (dirty_clip kapsamasinin 2. adimi; 1. adim tests/proofs/kern_gfx_cpu.c p_dirty_*): her zoom ([0.02, 50]
     icindeki BUTUN float'lar) ve her blok kenari icin, kenardan (w = zoom * u) 1 piksel oteki ornek kirli blogun hicbir
     tekselini okumaz. Ornek konumu p'de tekduzedir (sabit inv >= 0 ile carpim, sabit ekleme, 2'nin kuvvetiyle carpim ve
     kesme: IEEE yuvarlamasi tekduze), bu yuzden sinirdaki tek p (disa dogru bir float oteye alinmis) daha uzaktaki
     butun p'leri kapsar. Kenar bloklari (0 ve 15) dirty_clip'te sinirsizdir.
   Son satir `gfx_cpu_exact_<birim>: inputs=N fail=0`. */
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#if defined(MP_UNIT_FRAME)
#include "gfx_cpu_frame_pure_dats.c"
#else
#include "gfx_cpu_edge_pure_dats.c"
#endif
#include "mp_names.h"

#define NT 16
struct job { int id; long n, bad, dn, dbad; };

#if defined(MP_UNIT_FRAME)
#define UNIT "frame"
typedef R_gfx_cpu_frame_pure__pb__pa tpx;
typedef R_gfx_cpu_frame_pure__xb__xx xpx;
typedef R_gfx_cpu_frame_pure__xs__zoom map_t;
static void dirty(struct job *j) {
  uint32_t lo, hi;
  float a = 0.02f, b = 50.0f;
  memcpy(&lo, &a, 4), memcpy(&hi, &b, 4);
  for (uint32_t u = lo + (uint32_t)j->id; u <= hi; u += NT) {
    float z;
    memcpy(&z, &u, 4);
    map_t m = L_gfx_cpu_frame_pure__map_of(0.0f, 0.0f, z);
    for (int k = 1; k < 16; k++) {
      /* sol: ilk kirli teksel 64 k; sag: son kirli teksel 64 k - 1 */
      int c0 = L_gfx_cpu_frame_pure__sample_right(m, nextafterf(z * (float)(k * 64 - 1) - 1.0f, INFINITY)) / 256;
      int c1 = L_gfx_cpu_frame_pure__sample_right(m, nextafterf(z * (float)(k * 64 + 1) + 1.0f, -INFINITY)) / 256;
      /* ust: son kirli satir 64 k - 1 (by1 = k - 1); alt: ilk kirli satir 64 k (by0 = k) */
      int r1 = L_gfx_cpu_frame_pure__sample_down(m, nextafterf(z * (float)(1023 - k * 64) - 1.0f, INFINITY)) / 256;
      int r0 = L_gfx_cpu_frame_pure__sample_down(m, nextafterf(z * (float)(1025 - k * 64) + 1.0f, -INFINITY)) / 256;
      j->dn += 4;
      j->dbad += (c0 + 1 >= 64 * k) + (c1 < 64 * k) + (r1 < 64 * k) + (r0 + 1 >= 64 * k);
    }
  }
}
static void *run(void *a) {
  struct job *j = a;
  dirty(j);
  tpx *line = calloc(32768, sizeof *line);
  xpx *fr = malloc(256 * sizeof *fr);
  for (int c = j->id; c < 256; c += NT)
    for (int wy = 0; wy <= 256; wy++) {
      for (int k = 0; k < 4; k++)
        for (int i = 0; i < 256; i++) {
          tpx *p = &line[k * 8192 + i];
          p->atslab__pa = p->atslab__pr = p->atslab__pg = p->atslab__pb = (unsigned char)c;
        }
      /* olcek 1/256 teksel / piksel: ardisik 256 sutun ardisik 256 yatay agirliktir */
      map_t m;
      m.atslab__xs = -128.5f + 1.0f, m.atslab__ys = 0.0f, m.atslab__inv = 1.0f / 256.0f, m.atslab__zoom = 256.0f;
      memset(fr, 0, 256 * sizeof *fr);
      L_gfx_cpu_frame_pure__onto_row(fr, line, 0, 0, 256, wy, m, 0);
      for (int i = 0; i < 256; i++) {
        int kx = L_gfx_cpu_frame_pure__sample_col(m, i);
        j->n++;
        j->bad += kx % 256 != i || fr[i].atslab__xr != c || fr[i].atslab__xg != c || fr[i].atslab__xb != c;
      }
    }
  free(line), free(fr);
  return NULL;
}
#else
#define UNIT "edge"
typedef R_gfx_cpu_edge_pure__ax__dy edge_t;
static uint64_t next(uint64_t *r) { *r ^= *r << 13, *r ^= *r >> 7, *r ^= *r << 17; return *r; }
static int within(uint64_t *r, int a, int b) { return a + (int)(next(r) % (uint64_t)((int64_t)b - a + 1)); }
/* kose: sinir deger, piksel merkezi, pencere icinde ya da butun aralikta */
static int coord(uint64_t *r) {
  const int m = 16777216;
  switch (next(r) % 4) {
    case 0: return within(r, 0, 1) ? m : -m;
    case 1: return 256 * within(r, 0, 8191) + 128;
    case 2: return within(r, 0, 256 * 8192);
    default: return within(r, -m, m);
  }
}
static void *run(void *a) {
  struct job *j = a;
  for (int hi = j->id; hi <= 8192; hi += NT)
    for (int t = 0; t <= hi; t++) {
      /* sagda <-> 256 p + 128 > 256 t <-> p >= t */
      j->n++;
      j->bad += L_gfx_cpu_edge_pure__col_search(0, 1, 256L * t, 0, hi) != t;
    }
  uint64_t r = 0x9e3779b97f4a7c15u * (uint64_t)(j->id + 1);
  for (int k = 0; k < 2000000; k++) {
    int ax = coord(&r), ay = coord(&r), bx = coord(&r), by = coord(&r), y = within(&r, 0, 8191);
    int x0 = within(&r, 0, 8192), x1 = within(&r, x0, 8192);
    if (by < ay) { int s = ay; ay = by, by = s; }
    edge_t e;
    e.atslab__ax = ax, e.atslab__ay = ay, e.atslab__dx = bx - ax, e.atslab__dy = by - ay;
    int p = S_edge_col(e, y, x0, x1);
    __int128 n = (__int128)(256 * y + 128 - ay) * (bx - ax);
#define RIGHT(q) ((__int128)(256 * (q) + 128 - ax) * (by - ay) > n)
    j->n++;
    j->bad += p < x0 || p > x1 || (p > x0 && RIGHT(p - 1)) || (p < x1 && !RIGHT(p));
    /* area2: iki carpim ve fark double'da KESIN; ayni kenar, ucuncu kose (cx, cy) a'dan yukarida degil */
    int cx = coord(&r), cy = coord(&r);
    if (cy < ay) cy = ay;
    j->bad += S_area2(ax, ay, bx, by, cx, cy) != (double)((__int128)(bx - ax) * (cy - ay) - (__int128)(cx - ax) * (by - ay));
  }
  return NULL;
}
#endif

int main(void) {
  static struct job js[NT];
  pthread_t th[NT];
  long n = 0, bad = 0, dn = 0, dbad = 0;
  for (int i = 0; i < NT; i++) js[i].id = i, pthread_create(&th[i], NULL, run, &js[i]);
  for (int i = 0; i < NT; i++) pthread_join(th[i], NULL), n += js[i].n, bad += js[i].bad, dn += js[i].dn, dbad += js[i].dbad;
  if (dn) fprintf(stderr, "gfx_cpu_exact_dirty: inputs=%ld fail=%ld\n", dn, dbad);
  fprintf(stderr, "gfx_cpu_exact_" UNIT ": inputs=%ld fail=%ld\n", n, bad);
  return bad != 0 || dbad != 0;
}
