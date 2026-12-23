/* tests/gfx_cpu/rot_main.c
 * gfx_cpu/rot_pure.dats deg_cos_sin TAM SAYIMI: (-360, 360) icindeki HER float derece girdisinde (isaretli sifirlar
 * dahil; 2 x 0x43B40000 deger) kosinus ve sinusun mutlak hatasi, uzun cift duyarlikli gercek degere gore, 2^-23'u asmaz.
 * Son satir (stderr): `gfx_cpu_rot: inputs=N fail=0 max=E`. */
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

void gcpu_cos_sin(float deg, float *c, float *s);
void gcpu_blocks(int a, int b, int c, int d, int e);
void gcpu_blocks(int a, int b, int c, int d, int e) { (void)a; (void)b; (void)c; (void)d; (void)e; }

#define NT 16
#define TOP 0x43B40000u /* 360.0f */
typedef struct { uint32_t lo, hi; uint64_t n, bad; double worst; } Job;

/* Referans: cift duyarlikta ceyrege indirgeme (kesin) + libm sin/cos; double hatasi < 2^-50. */
static void ref(double d, double *c, double *s) {
  double k = nearbyint(d / 90.0), r = (d - 90.0 * k) * (3.14159265358979323846 / 180.0);
  double cr = cos(r), sr = sin(r);
  switch ((int)k & 3) {
    case 0: *c = cr; *s = sr; break;
    case 1: *c = -sr; *s = cr; break;
    case 2: *c = -cr; *s = -sr; break;
    default: *c = sr; *s = -cr; break;
  }
}

static void *work(void *p) {
  Job *j = p;
  for (uint32_t u = j->lo; u < j->hi; u++)
    for (int g = 0; g < 2; g++) {
      uint32_t bits = u | (g ? 0x80000000u : 0);
      float d, c, s;
      double ec, es;
      memcpy(&d, &bits, 4);
      gcpu_cos_sin(d, &c, &s);
      ref((double)d, &ec, &es);
      double e = fmax(fabs((double)c - ec), fabs((double)s - es));
      j->n++;
      if (!(e <= 0x1p-23)) j->bad++;
      if (e > j->worst) j->worst = e;
    }
  return 0;
}

int main(void) {
  pthread_t t[NT];
  Job j[NT];
  uint64_t n = 0, bad = 0;
  double w = 0;
  for (uint32_t i = 0; i < NT; i++) {
    j[i] = (Job){(uint32_t)((uint64_t)TOP * i / NT), (uint32_t)((uint64_t)TOP * (i + 1) / NT), 0, 0, 0};
    pthread_create(&t[i], 0, work, &j[i]);
  }
  for (int i = 0; i < NT; i++) {
    pthread_join(t[i], 0);
    n += j[i].n; bad += j[i].bad; w = fmax(w, j[i].worst);
  }
  fprintf(stderr, "gfx_cpu_rot: inputs=%llu fail=%llu max=%.3f*2^-24\n", (unsigned long long)n, (unsigned long long)bad, w * 0x1p24);
  return bad != 0 || n != 2ull * TOP;
}
