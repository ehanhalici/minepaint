/* tests/windows/gfx_pure_main.c: src/gfx_dx saf dosyalarinin Linux testi (ASan + UBSan; Windows gerekmez). Iddialar:
 *   1. ilkel -> ucgen: her ilkel turu icin uretilen ucgenler, C'de kurulan bagimsiz listeyle kose kose aynidir (sayi, sira,
 *      konum, renk, doku koordinati); cok uzun ilkel dizi bosalmalarindan etkilenmez;
 *   2. dolgu ve cerceve GL'nin piksellerini, her pikseli tam bir kez kaplar;
 *   3. dab koseleri cift duyarlikli T R S donusumunden en cok 1/512 piksel sapar;
 *   4. kose halkasi: yazilan yer sinirdadir ve son yenilemeden beri yazilanlarla kesismez;
 *   5. boyut karari ve HRESULT siniflari tablosu.
 * Son satir (stderr): `gfx_dx_pure: total=N fail=0`. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float x, y, u, v, r, g, b, a; } Vert;
Vert *gp_verts(void);
void gp_verts_free(Vert *v);
int gp_dab(Vert *vs, int tx, int ty, float x, float y, float r, float hard, float aspect, float angle);
size_t gp_pen_size(void);
void gp_pen_set(void *p, int w, int h, float scale);
int gp_cmd(void *p, Vert *vs, int n, int tag, int prim, float x0, float y0, float x1, float y1, float r, float g, float b, float a);
int gp_ring(int u, int n, int *mode);
int gp_fit(int ow, int oh, int w, int h, int seen, int lost);
int gp_hr(int r);
float gp_cos_sin(float deg, float *s);
void gp_batch(int m, int tex);

enum { STATE2D, FILL, FRAME, BEGIN, COLOR3, COLOR4, VERTEX, VERTEXC, END, TEXON, VERTEXT };
#define BATCH 3072
#define CMD 24
#define RING 65536

static long g_total, g_fail;
static void check(int ok, const char *what, long k) {
  g_total++;
  if (!ok && ++g_fail < 30) fprintf(stderr, "FAIL #%ld: %s\n", k, what);
}
static uint32_t rng = 99;
static uint32_t rnd(void) { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
static int ri(int lo, int hi) { return lo + (int)(rnd() % (uint32_t)(hi - lo + 1)); }
static float rf(float lo, float hi) { return lo + (hi - lo) * (float)(rnd() % 100000) / 100000.0f; }

/* --- cizilen parcalarin birlesimi --- */
static Vert *g_vs;
static _Alignas(16) unsigned char g_pen[512];
static Vert g_got[400000];
static int g_ngot, g_nbuf, g_tex[64], g_ntex, g_max;

void gp_batch(int m, int tex) {
  memcpy(g_got + g_ngot, g_vs, (size_t)m * sizeof(Vert));
  g_ngot += m;
  if (g_ntex < 64) g_tex[g_ntex++] = tex;
}
static void cmd(int tag, int prim, float x0, float y0, float x1, float y1, float r, float g, float b, float a) {
  g_nbuf = gp_cmd(g_pen, g_vs, g_nbuf, tag, prim, x0, y0, x1, y1, r, g, b, a);
  if (g_nbuf > g_max) g_max = g_nbuf;
}
static void begin(int w, int h, float s) { gp_pen_set(g_pen, w, h, s); g_ngot = g_nbuf = g_ntex = 0; }
static void finish(void) { gp_batch(g_nbuf, -1); g_nbuf = 0; }

/* --- 1. ilkeller --- */
static void primitives(void) {
  static Vert in[4000], want[30000];
  for (int k = 0; k < 4000; k++) {
    int prim = k % 5, n = k % 100 == 0 ? ri(2000, 4000) : ri(0, 40), w = ri(1, 3000), h = ri(1, 2000), m = 0, textured = ri(0, 3) == 0;
    float s = (float)ri(3, 8) * 0.25f, ax = 2.0f / (float)w, ay = 2.0f / (float)h;
    float c[4] = {0, 0, 0, 0};
    begin(w, h, s);
    if (textured) cmd(TEXON, 0, 0, 0, 0, 0, 0, 0, 0, 0);
    cmd(BEGIN, prim, 0, 0, 0, 0, 0, 0, 0, 0);
    for (int i = 0; i < n; i++) {
      float x = rf(-50, 900), y = rf(-50, 900), u = 0, v = 0;
      if (textured) { u = rf(0, 1); v = rf(0, 1); cmd(VERTEXT, 0, x, y, 0, 0, u, v, 0, 0); }
      else if (ri(0, 1)) { for (int j = 0; j < 4; j++) c[j] = rf(0, 1); cmd(VERTEXC, 0, x, y, 0, 0, c[0], c[1], c[2], c[3]); }
      else {
        if (ri(0, 1)) { for (int j = 0; j < 3; j++) c[j] = rf(0, 1); c[3] = 1; cmd(COLOR3, 0, 0, 0, 0, 0, c[0], c[1], c[2], 0.3f); }
        cmd(VERTEX, 0, x, y, 0, 0, 0, 0, 0, 0);
      }
      Vert q = {ax * (s * x) - 1.0f, 1.0f - ay * (s * y), u, v, c[0], c[1], c[2], c[3]};
      if (textured) { q.u = (float)((double)(w - 100 > 0 ? w - 100 : 0) / w + (double)u * 100 / w); q.v = (1 - v); }
      in[i] = q;
    }
    cmd(END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
    finish();
#define TRI(A, B, C) do { want[m++] = in[A]; want[m++] = in[B]; want[m++] = in[C]; } while (0)
    if (prim == 0) for (int i = 0; i + 3 < n; i += 4) { TRI(i, i + 1, i + 2); TRI(i, i + 2, i + 3); }
    if (prim == 1) for (int i = 0; i + 3 < n; i += 2) { TRI(i, i + 1, i + 3); TRI(i, i + 3, i + 2); }
    if (prim == 2) for (int i = 1; i + 1 < n; i++) TRI(0, i, i + 1);
    if (prim == 3) for (int i = 0; i + 2 < n; i += 3) TRI(i, i + 1, i + 2);
    if (prim == 4) for (int i = 0; i + 2 < n; i++) TRI(i, i + 1, i + 2);
    check(g_ngot == m, "ucgen sayisi", k);
    int same = g_ngot == m;
    for (int i = 0; same && i < m; i++) {
      const Vert *p = &g_got[i], *q = &want[i];
      same = p->x == q->x && fabsf(p->y - q->y) <= 0.01f * ay && p->r == q->r && p->g == q->g && p->b == q->b && p->a == q->a &&
             fabsf(p->u - q->u) < 1e-5f && fabsf(p->v - q->v) < 1e-5f;
    }
    check(same, "ucgenlerin sirasi ve degerleri", k);
  }
  check(g_max <= BATCH - CMD, "dizide hep bir komutluk yer kalir", g_max);
}

/* --- 2. dolgu ve cerceve: merkez kapsamasi --- */
static int g_hits[200][200];
static void cover(int w, int h) {
  memset(g_hits, 0, sizeof g_hits);
  for (int i = 0; i + 5 < g_ngot; i += 6) { /* dortgen: (0, 1, 2) (0, 2, 3) */
    double x0 = ((double)g_got[i].x + 1) * w / 2, x1 = ((double)g_got[i + 1].x + 1) * w / 2;
    double y0 = (1 - (double)g_got[i].y) * h / 2, y1 = (1 - (double)g_got[i + 2].y) * h / 2;
    int a = (int)lround(x0), b = (int)lround(x1), c = (int)lround(y0), d = (int)lround(y1);
    check(fabs(x0 - a) < 1e-3 && fabs(x1 - b) < 1e-3 && fabs(y0 - c) < 1e-3 && fabs(y1 - d) < 1e-3, "kenar piksel sinirinda", i);
    for (int y = c < 0 ? 0 : c; y < d && y < h; y++) for (int x = a < 0 ? 0 : a; x < b && x < w; x++) g_hits[y][x]++;
  }
}
static void boxes(void) {
  const int w = 160, h = 128;
  for (int k = 0; k < 20000; k++) {
    float q = k % 3 == 0 ? 1 : k % 3 == 1 ? 0.5f : 0.01f, s = k % 7 ? 1 : 1.25f;
    float x0 = (float)ri(-10, 90) + q * (float)ri(0, 99) * (q < 0.1f), y0 = (float)ri(-10, 70) + (q == 0.5f ? 0.5f : 0);
    float x1 = x0 + (float)ri(0, 40) * q, y1 = y0 + (float)ri(0, 40) * q;
    if (ri(0, 9) == 0) { float t = x0; x0 = x1; x1 = t; }
    double X0 = (double)(s * fminf(x0, x1)), X1 = (double)(s * fmaxf(x0, x1)), Y0 = (double)(s * y0), Y1 = (double)(s * y1);
    begin(w, h, s);
    cmd(FILL, 0, x0, y0, x1, y1, 1, 1, 1, 1);
    finish();
    cover(w, h);
    int bad = 0;
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++)
      bad += g_hits[y][x] != (x + 0.5 >= X0 && x + 0.5 < X1 && y + 0.5 > Y0 && y + 0.5 <= Y1);
    check(bad == 0, "dolgu: merkezi icinde olan pikseller, bir kez", k);
    begin(w, h, s);
    cmd(FRAME, 0, x0, y0, x1, y1, 1, 1, 1, 1);
    finish();
    cover(w, h);
    int c0 = (int)ceil(X0) - 1, c1 = (int)ceil(X1) - 1, r0 = (int)floor(Y0), r1 = (int)floor(Y1);
    bad = 0;
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
      int in = x >= c0 && x <= c1 && y >= r0 && y <= r1, ring = in && (x == c0 || x == c1 || y == r0 || y == r1);
      bad += g_hits[y][x] != ring;
    }
    check(bad == 0, "cerceve: 1 piksellik halka, bir kez", k);
  }
}

/* --- 3. dab --- */
static void dabs(void) {
  double worst = 0;
  for (int k = 0; k < 20000; k++) {
    int tx = ri(-3, 3), ty = ri(-3, 3);
    float x = (float)(tx * 1024) + rf(-60, 1090), y = (float)(ty * 1024) + rf(-60, 1090), r = rf(0.3f, 120), hard = rf(0, 1), as = rf(1, 9), an = rf(-359, 359);
    int n = gp_dab(g_vs, tx, ty, x, y, r, hard, as, an);
    check(n == 48 || n == 96, "yelpaze 16 ucgen", n);
    /* merkez: butun ucgenlerin ilk kosesi */
    double cx = (double)x - tx * 1024, cy = (ty + 1) * 1024 - (double)y, big = 0;
    for (int i = 0; i < n; i += 3) {
      worst = fmax(worst, fmax(fabs(((double)g_vs[i].x + 1) * 512 - cx), fabs((1 - (double)g_vs[i].y) * 512 - cy)));
      check(memcmp(&g_vs[i + 2], &g_vs[i % 48 == 45 ? i + 1 : i + 4], i % 48 == 45 ? 0 : sizeof(Vert)) == 0, "ucgenler ortak kenarli", i);
      big = fmax(big, hypot(((double)g_vs[i + 1].x + 1) * 512 - cx, (1 - (double)g_vs[i + 1].y) * 512 - cy));
    }
    /* en uzak kose uzun eksendedir: yon atan2(sin, cos), y yukari */
    double c = cos((double)an * M_PI / 180), s = sin((double)an * M_PI / 180), far = 0;
    for (int i = n - 48; i < n; i += 3) far = fmax(far, fabs((((double)g_vs[i + 1].x + 1) * 512 - cx) * c - ((1 - (double)g_vs[i + 1].y) * 512 - cy) * s));
    check(fabs(far - big) <= 0.01 * big + 0.01, "uzun eksen acisi", k);
  }
  fprintf(stderr, "dab merkezi en buyuk sapma %.6f piksel\n", worst);
  check(worst <= 1.0 / 512, "dab konumu", (long)(worst * 1e6));
}

/* (-360, 360) araliginda her 97. binary32 ve katlama sinirlari. */
static void angles(void) {
  double worst = 0;
  long n = 0;
  uint32_t top;
  float lim = 360.0f;
  memcpy(&top, &lim, 4);
  for (uint32_t u = 0; u < top; u += 97) {
    float d, s, c;
    memcpy(&d, &u, 4);
    c = gp_cos_sin(d, &s);
    double a = (double)d * M_PI / 180;
    worst = fmax(worst, fmax(fabs((double)c - cos(a)), fabs((double)s - sin(a))));
    float s2, c2 = gp_cos_sin(-d, &s2);
    if (c2 != c || s2 != -s) check(0, "ters aci", (long)u);
    n++;
  }
  static const float edge[][3] = {{0, 1, 0}, {90, 0, 1}, {180, -1, 0}, {270, 0, -1}, {-90, 0, -1}};
  for (int i = 0; i < 5; i++) { float s, c = gp_cos_sin(edge[i][0], &s); check(c == edge[i][1] && s == edge[i][2], "dik acilar tam", i); }
  fprintf(stderr, "aci: %ld deger, en buyuk hata 2^%.2f\n", n, log2(worst));
  check(worst <= 0x1p-22, "cos/sin hatasi", (long)(worst * 1e12));
}

/* --- 4. halka --- */
static void ring(void) {
  static unsigned char used[RING];
  int u = RING, mode = 0;
  long kept = 0;
  for (int k = 0; k < 300000; k++) {
    int n = k % 50 ? ri(1, 96) : ri(1, BATCH), v = gp_ring(u, n, &mode);
    if (mode == 4) { memset(used, 0, sizeof used); check(v == 0, "yenilenen halka bastan", k); }
    else { kept++; check(mode == 5 && v == u, "suren halka kaldigi yerden", k); }
    check(v >= 0 && v + n <= RING, "sinir", k);
    int clash = 0;
    for (int i = v; i < v + n; i++) { clash |= used[i]; used[i] = 1; }
    check(!clash, "ekran kartinin okudugu kose ezilmez", k);
    u = v + n;
  }
  check(kept > 290000, "yenileme seyrek", kept);
  gp_ring(RING, 1, &mode);
  check(mode == 4, "yeni tampon ilk eslemede yenilenir", mode);
}

/* --- 5. tablolar --- */
static void tables(void) {
  static const int fit[][7] = { /* ow oh w h seen lost -> */
    {640, 480, 640, 480, 1, 0, 0}, {640, 480, 641, 480, 1, 0, 1}, {640, 480, 640, 480, 0, 0, 1}, {640, 480, 0, 480, 1, 0, 0},
    {640, 480, 640, -1, 0, 0, 0}, {640, 480, 16384, 16384, 1, 0, 1}, {640, 480, 16385, 480, 1, 0, 2}, {640, 480, 2147483647, 1, 1, 0, 2},
    {1, 1, 640, 480, 1, 1, 0}, {0, 0, 1, 1, 0, 0, 1}, {640, 480, -2147483647 - 1, 1, 1, 0, 0}};
  for (size_t i = 0; i < sizeof fit / sizeof *fit; i++)
    check(gp_fit(fit[i][0], fit[i][1], fit[i][2], fit[i][3], fit[i][4], fit[i][5]) == fit[i][6], "boyut karari", (long)i);
  static const uint32_t hr[][2] = {{0, 0}, {1, 0}, {0x087A0001u, 1}, {0x8007000Eu, 2}, {0x887A0005u, 3}, {0x887A0006u, 3}, {0x887A0007u, 3},
                                   {0x887A0020u, 3}, {0x80004005u, 4}, {0x80070057u, 4}, {0x887A0001u, 4}};
  for (size_t i = 0; i < sizeof hr / sizeof *hr; i++) check(gp_hr((int)hr[i][0]) == (int)hr[i][1], "HRESULT sinifi", (long)i);
}

int main(void) {
  g_vs = gp_verts();
  check(gp_pen_size() <= sizeof g_pen, "kalemin yeri", (long)gp_pen_size());
  primitives();
  boxes();
  dabs();
  angles();
  ring();
  tables();
  gp_verts_free(g_vs);
  fprintf(stderr, "gfx_dx_pure: total=%ld fail=%ld\n", g_total, g_fail);
  return g_fail != 0;
}
