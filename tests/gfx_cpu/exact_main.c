/* tests/gfx_cpu/exact_main.c: iki kucuk ayrik uzayin TAM SAYIMI. Uretilen C'deki GERCEK yerel islevler cagrilir (adlar:
   tests/proofs/gen_names.py); -D MP_UNIT_FRAME / MP_UNIT_RASTER ile birer birim girer.

   weights (onto_row): dort komsu teksel ayni ise sonuc, her (wx, wy) agirliginda o tekselin agirliksiz bindirmesidir.
     Bir kanalin yolu yalniz kendi degeri ve agirliklarla belirlenir (mid_lerp kanallari ayri ayri toplar) ve hedefe
     yalniz yuvarlanmis kanal girer (onto_ch): 256 kanal degeri x 256 wx x 257 wy BUTUN uzaydir. Hedef 0 iken
     cikti, yuvarlanmis kanalin kendisidir ve c olmalidir.
   edge_col: ikili arama, tekduze sinamanin ilk dogru pikselini verir. Tekduze sinama = esik t; arama yalniz
     (lo + hi) / 2 ile bolunur ve lo, hi, t birlikte k kaydirilinca orta nokta da k kayar, yani lo = 0 geneldir:
     0 <= t <= hi <= IMAGE_SIDE BUTUN uzaydir (right_of'un tekduzeligi: tests/proofs/kern_gfx_cpu.c G3).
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
#include "gfx_cpu_raster_pure_dats.c"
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
#define UNIT "raster"
typedef R_gfx_cpu_raster_pure__a__dy edge_t;
static void *run(void *a) {
  struct job *j = a;
  edge_t e;
  memset(&e, 0, sizeof e);
  e.atslab__dy = 1.0;
  for (int hi = j->id; hi <= 8192; hi += NT)
    for (int t = 0; t <= hi; t++) {
      /* sagda <-> 256 p + 128 > 256 t <-> p >= t */
      j->n++;
      j->bad += L_gfx_cpu_raster_pure__edge_col(e, 256.0 * t, 0, hi) != t;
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
