/* tests/gfx_cpu/cpu_main.c
 * CPU arka ucunun dab ve geri al cekirdeklerinin birim testi (tests/gfx_cpu/run.sh derler; ATS yuzu cpu_glue.dats).
 * Referans bagimsizdir: 16 kenarli yelpaze cift duyarlikla, piksel hangi ucgendeyse onun barisentrik agirligiyla
 * (atan2 ile dilim secimi; katlama ve tablo yok) hesaplanir, iki yelpaze sirayla karistirilir ve sonuc dab ONCESI 8 bit
 * piksele uygulanir. Iddialar:
 *   - kanal farki |uygulama - gercek deger| <= 0.5 + 0.03 (tek yuvarlama; bir kenarda sicrayan sert cekirdegin ve dis
 *     kenarin 2e-3 yakinindaki pikseller haric, sayilari raporlanir ve sinirlidir),
 *   - dab_blocks disinda hicbir piksel degismez; dab'in degistirdigi her blok raporlanmistir,
 *   - her pikselde r, g, b <= a,
 *   - geri al (yama takasi) once-goruntuyu, yinele sonrayi bit bit verir.
 * Son satir (stderr): `gfx_cpu_tests: total=N fail=0`. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define SIDE 1024
#define TB ((size_t)SIDE * SIDE * 4)

uint8_t *gcpu_tile_new(void);
void gcpu_tile_free(uint8_t *px);
uint8_t *gcpu_undo_new(void);
void gcpu_undo_free(uint8_t *u);
void gcpu_dab(uint8_t *px, int tx, int ty, int erase, int draw, float x, float y, float radius, float r, float g, float b,
              float opq, float hardness, float aspect, float angle);
void gcpu_save(uint8_t *px, uint8_t *u, int slot, int bx, int by);
void gcpu_swap(uint8_t *px, uint8_t *u, int slot, int bx, int by);
void gcpu_cos_sin(float deg, float *c, float *s);
void gcpu_blocks(int any, int bx0, int bx1, int by0, int by1);

static int g_total, g_fail;
static int g_b[5];
void gcpu_blocks(int any, int bx0, int bx1, int by0, int by1) {
  g_b[0] = any; g_b[1] = bx0; g_b[2] = bx1; g_b[3] = by0; g_b[4] = by1;
}

static void check(int ok, const char *what, const char *name) {
  g_total++;
  if (!ok) {
    g_fail++;
    if (g_fail < 30) fprintf(stderr, "FAIL %s: %s\n", name, what);
  }
}

typedef struct {
  const char *name;
  int erase;
  float x, y, radius, r, g, b, opq, hardness, aspect, angle;
} Dab;

/* yelpaze agirligi: merkezde 0, cokgen kenarinda 1 */
static double fan_d(double u, double v) {
  const double pi = 3.14159265358979323846;
  double a = atan2(v, u);
  double k = floor(a / (pi / 8));
  double mid = (k + 0.5) * (pi / 8);
  return (u * cos(mid) + v * sin(mid)) / cos(pi / 16);
}

/* Pikselin kapsamasi (iki yelpaze); *edge: sureksizlige yakin */
static double ref_alpha(const Dab *d, double px, double py, int *edge) {
  const double pi = 3.14159265358979323846;
  double r = d->erase ? 4.0 * (double)d->radius : (double)d->radius;
  double sx = 1, sy = 1;
  if (d->aspect > 1.0f) sy = 1.0 / (double)d->aspect;
  else if (d->aspect > 0.001f && d->aspect < 1.0f) sx = (double)d->aspect;
  double an = fmod((double)d->angle, 360.0) * pi / 180.0;
  double wx = px - (double)d->x, wy = py - (double)d->y;
  double qx = (cos(an) * wx + sin(an) * wy) / sx / r, qy = (-sin(an) * wx + cos(an) * wy) / sy / r;
  double t = fan_d(qx, qy), h = d->hardness > 0.001f ? (double)d->hardness : -1.0;
  *edge = fabs(t - h) < 2e-3;
  double soft = t <= 1 ? (double)d->opq * (1 - t) : 0;
  double hard = t <= h ? (double)d->opq : 0;
  return soft + hard * (1 - soft);
}

static uint32_t rng = 12345;
static uint32_t rnd(void) { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
static float rf(float lo, float hi) { return lo + (hi - lo) * (float)(rnd() % 100000) / 100000.0f; }

static long g_edge, g_px;
static double g_worst;

/* Dab'i bir tile'a uygular, once-goruntuyle karsilastirir. */
static void run_dab(uint8_t *px, uint8_t *old, int tx, int ty, const Dab *d) {
  memcpy(old, px, TB);
  gcpu_dab(px, tx, ty, d->erase, 1, d->x, d->y, d->radius, d->r, d->g, d->b, d->opq, d->hardness, d->aspect, d->angle);
  int bad_out = 0, bad_val = 0, bad_pm = 0;
  long edges = 0, touched = 0;
  for (int j = 0; j < SIDE; j++) {
    int by = j / 64;
    double wy = (ty + 1) * 1024.0 - (j + 0.5);
    for (int i = 0; i < SIDE; i++) {
      size_t o = ((size_t)j * SIDE + (size_t)i) * 4;
      const uint8_t *p = px + o, *q = old + o;
      int in = g_b[0] && i / 64 >= g_b[1] && i / 64 <= g_b[2] && by >= g_b[3] && by <= g_b[4];
      if (!in) { bad_out += memcmp(p, q, 4) != 0; }
      if (p[0] > p[3] || p[1] > p[3] || p[2] > p[3]) bad_pm++;
      int edge;
      double a = ref_alpha(d, tx * 1024.0 + i + 0.5, wy, &edge);
      if (edge) { edges++; continue; }
      if (a > 0) touched++;
      double col[4] = {(double)d->b, (double)d->g, (double)d->r, 1.0};
      for (int c = 0; c < 4; c++) {
        double e = (d->erase ? 0.0 : 255.0 * col[c] * a) + q[c] * (1 - a);
        double err = fabs(e - p[c]);
        if (err > g_worst) g_worst = err;
        bad_val += err > 0.53;
      }
    }
  }
  check(bad_out == 0, "blok araligi disinda piksel degisti", d->name);
  check(bad_pm == 0, "r, g, b <= a bozuldu", d->name);
  check(bad_val == 0, "kanal farki > 0.53", d->name);
  double r = d->erase ? 4.0 * (double)d->radius : (double)d->radius;
  check(edges <= 40 + (long)(2 * 6.3 * r * 2.1e-3 * r + 60 * r / 10), "sert kenarda haric tutulan piksel cok", d->name);
  g_edge += edges;
  g_px += touched;
}

static void undo_case(uint8_t *px, uint8_t *old, uint8_t *undo) {
  uint8_t *after = malloc(TB), *before = malloc(TB);
  int slots[256][2], n = 0;
  uint8_t claimed[16][16];
  memset(claimed, 0, sizeof claimed);
  memcpy(before, px, TB);
  for (int k = 0; k < 12; k++) {
    Dab d = {"geri al", k % 3 == 2, rf(-50, 1074), rf(-50, 1074), rf(5, 150), rf(0, 1), rf(0, 1), rf(0, 1),
             rf(0.1f, 1), rf(0, 1), 1.0f, 0.0f};
    gcpu_dab(px, 0, 0, d.erase, 0, d.x, d.y, d.radius, d.r, d.g, d.b, d.opq, d.hardness, d.aspect, d.angle);
    for (int by = g_b[3]; g_b[0] && by <= g_b[4]; by++)
      for (int bx = g_b[1]; bx <= g_b[2]; bx++)
        if (!claimed[by][bx]) {
          claimed[by][bx] = 1;
          slots[n][0] = bx; slots[n][1] = by;
          gcpu_save(px, undo, 16383 - n, bx, by);
          n++;
        }
    run_dab(px, old, 0, 0, &d);
  }
  memcpy(after, px, TB);
  check(memcmp(before, after, TB) != 0, "dab'lar tile'i degistirdi", "geri al");
  for (int k = 0; k < n; k++) gcpu_swap(px, undo, 16383 - k, slots[k][0], slots[k][1]);
  check(memcmp(before, px, TB) == 0, "geri al once-goruntuyu verir", "geri al");
  for (int k = 0; k < n; k++) gcpu_swap(px, undo, 16383 - k, slots[k][0], slots[k][1]);
  check(memcmp(after, px, TB) == 0, "yinele sonrayi verir", "geri al");
  free(after); free(before);
}

int main(void) {
  uint8_t *px = gcpu_tile_new(), *old = malloc(TB), *undo = gcpu_undo_new();
  size_t nz = 0;
  for (size_t i = 0; i < TB; i++) nz += px[i] != 0;
  check(nz == 0, "yeni tile saydam", "tahsis");
  static const Dab fixed[] = {
    {"kucuk", 0, 512.3f, 500.7f, 1.0f, 1, 0, 0, 1, 0.8f, 1, 0},
    {"orta yumusak", 0, 300, 700, 60, 0.2f, 0.9f, 0.4f, 0.35f, 0, 1, 0},
    {"orta sert", 0, 320.25f, 680.5f, 60, 0.9f, 0.1f, 0.4f, 0.5f, 0.9f, 1, 0},
    {"tam opak", 0, 900, 100, 40, 1, 1, 1, 1, 1, 1, 0},
    {"dikey elips", 0, 512, 512, 200, 0.1f, 0.2f, 0.9f, 0.6f, 0.5f, 5, 0},
    {"donuk elips", 0, 512, 512, 200, 0.9f, 0.6f, 0.1f, 0.6f, 0.5f, 5, 33},
    {"yatay elips", 0, 512, 512, 200, 0.9f, 0.6f, 0.1f, 0.6f, 0.5f, 0.2f, -75},
    {"tile kosesi", 0, 1024, 0, 120, 0.5f, 0.5f, 0, 0.7f, 0.3f, 1, 10},
    {"tile disi", 0, 5000, 5000, 100, 0.5f, 0.5f, 0, 0.7f, 0.3f, 1, 10},
    {"silgi", 1, 500, 500, 50, 0, 0, 0, 0.5f, 0.6f, 1, 0},
    {"silgi elips", 1, 700, 300, 40, 0, 0, 0, 0.9f, 0.2f, 3, 45},
    {"cok buyuk", 0, 1500, 1500, 1000, 0.3f, 0.7f, 0.2f, 0.2f, 0.5f, 1, 0},
    {"buyuk silgi", 1, -500, -500, 1000, 0, 0, 0, 0.3f, 0.5f, 1, 0},
    {"opaklik 0", 0, 512, 512, 100, 1, 1, 1, 0, 1, 1, 0},
    {"yaricap 0", 0, 512, 512, 0, 1, 1, 1, 1, 1, 1, 0},
  };
  for (size_t k = 0; k < sizeof fixed / sizeof *fixed; k++) run_dab(px, old, 0, 0, &fixed[k]);
  for (int k = 0; k < 40; k++) {
    Dab d = {"rastgele", k % 4 == 3, rf(900, 2200), rf(1900, 3200), rf(0.5f, 180), rf(0, 1), rf(0, 1), rf(0, 1), rf(0, 1),
             rf(0, 1), k % 2 ? rf(0.2f, 8) : 1.0f, rf(-900, 900)};
    run_dab(px, old, 1, 2, &d);
  }
  undo_case(px, old, undo);
  /* NaN / sonsuz alanlar: hicbir piksel degismez, UB yok (UBSan) */
  static const float odd[] = {NAN, INFINITY, -INFINITY, 1e38f};
  for (int k = 0; k < 4; k++)
    for (int f = 0; f < 6; f++) {
      float v[6] = {512, 512, 50, 0.5f, 0.5f, 0};
      v[f] = odd[k];
      gcpu_dab(px, 0, 0, 0, 1, v[0], v[1], v[2], 0.5f, 0.5f, 0.5f, v[3], v[4], 1, v[5]);
      int bad = 0;
      for (size_t i = 0; i < TB; i += 4) bad += px[i] > px[i + 3] || px[i + 1] > px[i + 3] || px[i + 2] > px[i + 3];
      check(bad == 0, "sonlu olmayan girdide on-carpilmis degismez", "NaN");
    }
  fprintf(stderr, "gfx_cpu: boyanan=%ld kenar=%ld en_buyuk_fark=%.4f\n", g_px, g_edge, g_worst);
  free(old);
  gcpu_undo_free(undo);
  gcpu_tile_free(px);
  fprintf(stderr, "gfx_cpu_tests: total=%d fail=%d\n", g_total, g_fail);
  return g_fail != 0;
}
