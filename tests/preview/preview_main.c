/* tests/preview/preview_main.c
 * Onizleme halkasi ve geometrisinin (src/canvas/preview_pure.dats) C surucusu: bagimsiz bir C referans modeline karsi
 * halka sarmasi, en yakin nokta, kuyruk, dikdortgen, daire yelpazesi, yaricap/opaklik ve birakma yetisme plani.
 * ATS sarmalayicilari tests/preview/preview_glue.dats'tadir (tests/preview/run.sh derler ve baglar).
 *
 * Referans model ayni SPESIFIKASYONU ayri bicimde yazar: tum itilen noktalar duz bir dizidir (halka degil), pencere
 * son min(N, PREVIEW_CAP) noktadir; en yakin nokta tam sayi koordinatlarda (kare mesafe float'ta KESIN) kaba kuvvetle
 * aranir, esitlikte daha yeni nokta secilir. Son satir (stderr): `preview_tests: total=N fail=F`.
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PREVIEW_CAP 256
#define PREVIEW_FAN 12

/* --- ATS (preview_glue.dats, preview_pure.dats) --- */
void *preview_new(void);
void preview_free(void *pv);
void pvt_reset(void *pv);
void pvt_push(void *pv, float x, float y, float p, double t);
void pvt_advance(void *pv, float sx, float sy);
int pvt_count(void *pv);
int pvt_wanted(int erase);
int pvt_path(void *pv, float sx, float sy);
int pvt_point(void *pv, float sx, float sy, int j);
int pvt_quad(void *pv, float sx, float sy, int j, float r);
int pvt_fan(float cx, float cy, float r, int v);
float pvt_radius(float b);
float pvt_alpha(float b);
int pvt_plan(void *pv, float sx, float sy, float rx, float ry);
int pvt_catch(void *pv, float sx, float sy, int j);
void pvt_release(void *pv, float rx, float ry, double t);

/* --- ATS'in cagirdigi geri cagrilar --- */
static struct { int start, n; } g_path;
static struct { float x, y; } g_xy;
static struct { float x0, y0, x1, y1, x2, y2, x3, y3; } g_quad;
static struct { int start, n, release; } g_plan;
static struct { float x, y, p; double t, dt; } g_sample;
void pvc_path(int start, int n) { g_path.start = start; g_path.n = n; }
void pvc_xy(float x, float y) { g_xy.x = x; g_xy.y = y; }
void pvc_quad(float x0, float y0, float x1, float y1, float x2, float y2, float x3, float y3) {
  g_quad.x0 = x0; g_quad.y0 = y0; g_quad.x1 = x1; g_quad.y1 = y1;
  g_quad.x2 = x2; g_quad.y2 = y2; g_quad.x3 = x3; g_quad.y3 = y3;
}
void pvc_plan(int start, int n, int release) { g_plan.start = start; g_plan.n = n; g_plan.release = release; }
void pvc_sample(float x, float y, float p, double t, double dt) {
  g_sample.x = x; g_sample.y = y; g_sample.p = p; g_sample.t = t; g_sample.dt = dt;
}

/* --- Sayac ve denetim --- */
static long g_total, g_fail;
static int g_printed;
#define CHECK(cond, ...) \
  do { \
    g_total++; \
    if (!(cond)) { \
      g_fail++; \
      if (g_printed < 25) { g_printed++; fprintf(stderr, "FAIL %s:%d: ", __FILE__, __LINE__); fprintf(stderr, __VA_ARGS__); fputc('\n', stderr); } \
    } \
  } while (0)

/* --- PRNG (xorshift64*, sabit tohum) --- */
static uint64_t g_rng = 0x9E3779B97F4A7C15ull;
static uint32_t rnd(void) {
  g_rng ^= g_rng >> 12; g_rng ^= g_rng << 25; g_rng ^= g_rng >> 27;
  return (uint32_t)((g_rng * 0x2545F4914F6CDD1Dull) >> 32);
}
static int rn(int n) { return (int)(rnd() % (uint32_t)n); }

/* --- Referans model: tum itilen noktalar --- */
#define MAXPTS 2000
static float mx_[MAXPTS], my_[MAXPTS], mp_[MAXPTS];
static double mt_[MAXPTS];
static int mn;                 /* itilen toplam nokta (reset'ten beri) */
static void *PV;

static int mcur;               /* modelin monoton imleci (mantiksal indeks) */

static int m_count(void) { return mn < PREVIEW_CAP ? mn : PREVIEW_CAP; }
static int m_base(void) { return mn - m_count(); } /* pencerenin ilk noktasinin modeldeki indeksi */

static void do_reset(void) { pvt_reset(PV); mn = 0; mcur = 0; }

static void do_push(float x, float y, float p, double t) {
  if (mn >= PREVIEW_CAP) mcur = mcur > 0 ? mcur - 1 : 0; /* dolu halka en eskiyi dusurur: imlec ayni noktada kalir */
  pvt_push(PV, x, y, p, t);
  mx_[mn] = x; my_[mn] = y; mp_[mn] = p; mt_[mn] = t;
  mn++;
}

static float m_d(int i, float sx, float sy) {
  float dx = mx_[m_base() + i] - sx, dy = my_[m_base() + i] - sy;
  return dx * dx + dy * dy;
}

/* Imleci ileri yurut: sonraki nokta daha uzak degilse (<=) ilerle, ilk artista dur. */
static void do_advance(float sx, float sy) {
  int c = m_count();
  pvt_advance(PV, sx, sy);
  while (mcur + 1 < c && m_d(mcur + 1, sx, sy) <= m_d(mcur, sx, sy)) mcur++;
}

static int near1(float a, float b) { return fabsf(a - b) <= 1e-4f * (1.0f + fabsf(a)); }

static void check_window(void) {
  int c = m_count();
  CHECK(pvt_count(PV) == c, "count %d != %d", pvt_count(PV), c);
}

/* Imleci S'ye ilerlet, sonra yolu modelle karsilastir (kuyruk = imlecten sonraki noktalar). */
static void check_path_at(float sx, float sy) {
  int c = m_count(), b = m_base(), k, n, j;
  do_advance(sx, sy);
  k = mcur;
  n = pvt_path(PV, sx, sy);
  if (c == 0) {
    CHECK(n == 0 && g_path.start == 0, "bos halka: n=%d start=%d", n, g_path.start);
    return;
  }
  CHECK(g_path.start == k + 1 && n == c - 1 - k, "yol: start=%d (beklenen %d) n=%d (beklenen %d)", g_path.start, k + 1, n, c - 1 - k);
  CHECK(pvt_point(PV, sx, sy, 0) == 1 && g_xy.x == sx && g_xy.y == sy, "nokta 0 = S");
  for (j = 1; j <= n; j++) {
    CHECK(pvt_point(PV, sx, sy, j) == 1 && g_xy.x == mx_[b + k + j] && g_xy.y == my_[b + k + j],
          "nokta %d: (%g,%g) beklenen (%g,%g)", j, g_xy.x, g_xy.y, mx_[b + k + j], my_[b + k + j]);
  }
}

/* --- Halka sarmasi, imlec ve kuyruk --- */
static void test_ring_wrap(void) {
  int i, t;
  do_reset();
  check_window();
  check_path_at(5.0f, 5.0f);
  for (i = 0; i < 1000; i++) {
    do_push((float)(i % 97), (float)((i * 7) % 89), 0.5f, 0.001 * i);
    if (i < 3 || i == PREVIEW_CAP - 1 || i == PREVIEW_CAP || i == PREVIEW_CAP + 1 || i % 37 == 0) {
      check_window();
      for (t = 0; t < 4; t++) check_path_at((float)rn(97), (float)rn(89));
    }
  }
  check_window();
  do_reset();
  check_window();
  CHECK(pvt_path(PV, 1.0f, 1.0f) == 0, "reset sonrasi yol bos");
}

/* Dolu halka en eski noktayi dusurunce imlec ayni NOKTAYI gostermeye devam eder (indeks 1 azalir, 0'da doyar). */
static void test_cursor_wrap(void) {
  int i, n;
  do_reset();
  for (i = 0; i < PREVIEW_CAP; i++) do_push((float)(10 * i), 0.0f, 0.5f, 0.01 * i);
  check_path_at(1000.0f, 0.0f); /* x = 1000 -> nokta 100 */
  CHECK(mcur == 100 && g_path.start == 101, "imlec nokta 100'de (start=%d)", g_path.start);
  for (i = 0; i < 50; i++) do_push((float)(10 * (PREVIEW_CAP + i)), 0.0f, 0.5f, 0.01 * (PREVIEW_CAP + i));
  n = pvt_path(PV, 1000.0f, 0.0f); /* imleci ilerletmeden: 50 nokta dustu, nokta 100 simdi mantiksal 50 */
  CHECK(g_path.start == 51 && n == PREVIEW_CAP - 1 - 50, "50 dusme sonrasi imlec 50 (start=%d n=%d)", g_path.start, n);
  CHECK(pvt_point(PV, 1000.0f, 0.0f, 1) == 1 && g_xy.x == 1010.0f, "imlecten sonraki nokta x=1010");
  for (i = 0; i < 200; i++) do_push((float)(10 * (PREVIEW_CAP + 50 + i)), 0.0f, 0.5f, 1.0 + 0.01 * i); /* imleci 0'a doyur */
  n = pvt_path(PV, 1000.0f, 0.0f);
  CHECK(g_path.start == 1 && n == PREVIEW_CAP - 1, "imlec 0'da doyar (start=%d n=%d)", g_path.start, n);
  check_path_at(1000.0f, 0.0f);
}

/* S geride noktalar arasinda: imlec son ulasilan noktada kalir, S'den sonraki kuyruk ona gore. */
static void test_lag_between(void) {
  int n;
  do_reset();
  do_push(0.0f, 0.0f, 0.5f, 0.0);
  do_push(100.0f, 0.0f, 0.5f, 0.1);
  do_push(200.0f, 0.0f, 0.5f, 0.2);
  do_push(300.0f, 0.0f, 0.5f, 0.3);
  do_advance(40.0f, 0.0f);   /* 0'a yakin */
  n = pvt_path(PV, 40.0f, 0.0f);
  CHECK(mcur == 0 && n == 3 && g_path.start == 1, "S 0-100 arasi, 0'a yakin: imlec 0 (n=%d)", n);
  do_advance(60.0f, 0.0f);   /* 100'e yakin */
  n = pvt_path(PV, 60.0f, 0.0f);
  CHECK(mcur == 1 && n == 2 && g_path.start == 2, "S 100'e yakin: imlec 1 (n=%d)", n);
  do_advance(150.0f, 0.0f);  /* 100 ile 200 tam ortasi: esitlikte ileri */
  n = pvt_path(PV, 150.0f, 0.0f);
  CHECK(mcur == 2 && n == 1, "esitlikte ileri: imlec 2 (n=%d)", n);
  do_advance(20.0f, 0.0f);   /* S geri kayarsa imlec geri gitmez */
  CHECK(mcur == 2, "imlec geri gitmez");
}

static void test_ties(void) {
  int n;
  do_reset();
  do_push(10.0f, 10.0f, 0.5f, 0.0);
  do_push(20.0f, 10.0f, 0.5f, 0.1);
  do_push(20.0f, 10.0f, 0.5f, 0.2);
  do_push(20.0f, 10.0f, 0.5f, 0.3);
  do_advance(20.0f, 10.0f);
  n = pvt_path(PV, 20.0f, 10.0f);
  CHECK(n == 0 && g_path.start == 4, "esitlikte ileri (ayni konumlu noktalar): n=%d start=%d", n, g_path.start);
  do_reset();
  do_push(10.0f, 10.0f, 0.5f, 0.0);
  do_push(20.0f, 10.0f, 0.5f, 0.1);
  do_push(20.0f, 10.0f, 0.5f, 0.2);
  do_push(20.0f, 10.0f, 0.5f, 0.3);
  do_advance(14.0f, 10.0f);
  n = pvt_path(PV, 14.0f, 10.0f);
  CHECK(n == 3 && g_path.start == 1, "S ilk noktaya yakin: n=%d start=%d", n, g_path.start);
}

static void test_random_cursor(void) {
  int round, i;
  for (round = 0; round < 300; round++) {
    int npts = 1 + rn(600);
    do_reset();
    for (i = 0; i < npts; i++) {
      do_push((float)(rn(2001) - 1000), (float)(rn(2001) - 1000), 0.5f, 0.004 * i);
      if (rn(4) == 0) check_path_at((float)(rn(2001) - 1000), (float)(rn(2001) - 1000));
    }
    for (i = 0; i < 5; i++) check_path_at((float)(rn(2001) - 1000), (float)(rn(2001) - 1000));
  }
}

/* Kendini kesen yollar: S, yolun `lag` nokta gerisindeki ham noktadadir; imlec her adimda o noktayi izler (basa ya da
 * ileri sicramaz), kuyruk yalniz son lag nokta kalir. */
static void follow(const float *px, const float *py, int np, int lag) {
  int i, n;
  do_reset();
  for (i = 0; i < np; i++) {
    int s = i >= lag ? i - lag : 0;
    do_push(px[i], py[i], 0.5f, 0.004 * i);
    check_path_at(px[s], py[s]);
    n = g_path.n;
    CHECK(n <= lag && (i < lag || n >= lag - 1), "kuyruk <= %d (i=%d n=%d cur=%d)", lag, i, n, mcur);
  }
}

static void test_self_crossing(void) {
  static float px[300], py[300];
  int i, n;
  float rx, ry;
  /* kapanan daire: 200 noktada baslangica doner, lag 10: birakmada kuyruk yalniz son birkac nokta */
  for (i = 0; i <= 200; i++) {
    px[i] = roundf(100.0f * cosf(2.0f * 3.14159265f * (float)i / 200.0f));
    py[i] = roundf(100.0f * sinf(2.0f * 3.14159265f * (float)i / 200.0f));
  }
  follow(px, py, 201, 10);
  /* birakma: bas noktaya (px[0], py[0]) = son nokta; S = nokta 190 -> yetisme planinda yalniz 10 nokta, dongu yeniden gonderilmez */
  rx = px[200]; ry = py[200];
  do_advance(px[190], py[190]);
  n = pvt_plan(PV, px[190], py[190], rx, ry);
  CHECK(g_plan.n <= 10 && g_plan.n >= 9 && g_plan.start >= 190, "kapanan daire: yetisme kuyrugu n=%d start=%d (dongu degil)", g_plan.n, g_plan.start);
  CHECK(n == 0, "birakma son noktayla ayni: release=0");
  /* sekiz (lemniscate), 240 nokta: merkezden iki kez gecer */
  for (i = 0; i < 240; i++) {
    float t = 2.0f * 3.14159265f * (float)i / 240.0f;
    px[i] = roundf(100.0f * cosf(t));
    py[i] = roundf(60.0f * sinf(2.0f * t));
  }
  follow(px, py, 240, 6);
  /* zigzag: ayni dogru uzerinde ileri-geri-ileri (konumlar tekrarlanir) */
  for (i = 0; i < 40; i++) { px[i] = (float)(10 * i); py[i] = 0.0f; }
  for (i = 0; i < 40; i++) { px[40 + i] = (float)(390 - 10 * i); py[40 + i] = 0.0f; }
  for (i = 0; i < 40; i++) { px[80 + i] = (float)(10 * i); py[80 + i] = 0.0f; }
  follow(px, py, 120, 4);
}

/* --- Dikdortgen --- */
static void test_quad(void) {
  float r = 2.0f;
  do_reset();
  do_push(0.0f, 0.0f, 0.5f, 0.0);
  do_push(10.0f, 0.0f, 0.5f, 0.1);
  do_push(10.0f, 0.0f, 0.5f, 0.2); /* sifir uzunluklu segment */
  do_push(10.0f, 10.0f, 0.5f, 0.3);
  /* S = (0,0) -> yol: S, (10,0), (10,0), (10,10) (nokta 0 = S, kuyruk 3 nokta) */
  CHECK(pvt_path(PV, 0.0f, 0.0f) == 3, "yol uzunlugu 3");
  CHECK(pvt_quad(PV, 0.0f, 0.0f, 0, r) == 1, "quad 0");
  CHECK(near1(g_quad.x0, 0.0f) && near1(g_quad.y0, 2.0f) && near1(g_quad.x1, 10.0f) && near1(g_quad.y1, 2.0f)
        && near1(g_quad.x2, 10.0f) && near1(g_quad.y2, -2.0f) && near1(g_quad.x3, 0.0f) && near1(g_quad.y3, -2.0f),
        "yatay segment koseleri: (%g,%g) (%g,%g) (%g,%g) (%g,%g)", g_quad.x0, g_quad.y0, g_quad.x1, g_quad.y1,
        g_quad.x2, g_quad.y2, g_quad.x3, g_quad.y3);
  CHECK(pvt_quad(PV, 0.0f, 0.0f, 1, r) == 1, "quad 1");
  CHECK(g_quad.x0 == 10.0f && g_quad.y0 == 0.0f && g_quad.x1 == 10.0f && g_quad.y1 == 0.0f && g_quad.x2 == 10.0f
        && g_quad.y2 == 0.0f && g_quad.x3 == 10.0f && g_quad.y3 == 0.0f, "sifir uzunluklu segment dejenere");
  CHECK(pvt_quad(PV, 0.0f, 0.0f, 2, r) == 1, "quad 2");
  /* (10,0) -> (10,10): normal (-10, 0)/10*2 = (-2, 0): a+n = (8,0), b+n = (8,10), b-n = (12,10), a-n = (12,0) */
  CHECK(near1(g_quad.x0, 8.0f) && near1(g_quad.y0, 0.0f) && near1(g_quad.x1, 8.0f) && near1(g_quad.y1, 10.0f)
        && near1(g_quad.x2, 12.0f) && near1(g_quad.y2, 10.0f) && near1(g_quad.x3, 12.0f) && near1(g_quad.y3, 0.0f),
        "dikey segment koseleri: (%g,%g) (%g,%g) (%g,%g) (%g,%g)", g_quad.x0, g_quad.y0, g_quad.x1, g_quad.y1,
        g_quad.x2, g_quad.y2, g_quad.x3, g_quad.y3);
  CHECK(pvt_quad(PV, 0.0f, 0.0f, PREVIEW_CAP, r) == 0, "j aralik disi");
}

static void test_quad_random(void) {
  int round, i;
  for (round = 0; round < 200; round++) {
    float r = 0.2f + (float)rn(500) * 0.1f;
    int npts = 2 + rn(40), n;
    do_reset();
    for (i = 0; i < npts; i++) do_push((float)(rn(401) - 200), (float)(rn(401) - 200), 0.5f, 0.004 * i);
    n = pvt_path(PV, mx_[0], my_[0]);
    for (i = 0; i < n; i++) {
      double ax, ay, bx, by, len, ux, uy;
      float sx = mx_[0], sy = my_[0];
      pvt_point(PV, sx, sy, i); ax = g_xy.x; ay = g_xy.y;
      pvt_point(PV, sx, sy, i + 1); bx = g_xy.x; by = g_xy.y;
      pvt_quad(PV, sx, sy, i, r);
      len = hypot(bx - ax, by - ay);
      if (len < 1e-3) continue;
      ux = (bx - ax) / len; uy = (by - ay) / len;
      /* a+n ve a-n, a'dan r uzakta ve yone dik; b tarafi ayni normal */
      CHECK(fabs(hypot(g_quad.x0 - ax, g_quad.y0 - ay) - r) <= 1e-3 * (1.0 + r), "a+n uzakligi");
      CHECK(fabs(hypot(g_quad.x3 - ax, g_quad.y3 - ay) - r) <= 1e-3 * (1.0 + r), "a-n uzakligi");
      CHECK(fabs((g_quad.x0 - ax) * ux + (g_quad.y0 - ay) * uy) <= 1e-3 * (1.0 + r), "a+n dik");
      CHECK(fabs((g_quad.x1 - g_quad.x0) - (bx - ax)) <= 1e-3 * (1.0 + r)
            && fabs((g_quad.y1 - g_quad.y0) - (by - ay)) <= 1e-3 * (1.0 + r), "ust kenar = segment");
      CHECK(fabs((g_quad.x0 + g_quad.x3) / 2.0 - ax) <= 1e-3 * (1.0 + r), "a ortasi");
    }
  }
}

/* --- Daire yelpazesi --- */
static void test_fan(void) {
  int v;
  float cx = 5.0f, cy = -3.0f, r = 7.0f;
  CHECK(pvt_fan(cx, cy, r, 0) == 1 && g_xy.x == cx && g_xy.y == cy, "v = 0 merkez");
  for (v = 1; v <= PREVIEW_FAN + 1; v++) {
    double ang = 2.0 * M_PI * (double)(v - 1) / PREVIEW_FAN;
    CHECK(pvt_fan(cx, cy, r, v) == 1, "v=%d", v);
    CHECK(fabs(hypot(g_xy.x - cx, g_xy.y - cy) - r) <= 1e-4 * r, "v=%d cevre uzakligi", v);
    CHECK(fabs(g_xy.x - (cx + r * cos(ang))) <= 1e-4 * r && fabs(g_xy.y - (cy + r * sin(ang))) <= 1e-4 * r,
          "v=%d acisi", v);
  }
  pvt_fan(cx, cy, r, 1);
  {
    float x1 = g_xy.x, y1 = g_xy.y;
    pvt_fan(cx, cy, r, PREVIEW_FAN + 1);
    CHECK(g_xy.x == x1 && g_xy.y == y1, "son kose ilkini kapatir");
  }
  CHECK(pvt_fan(cx, cy, r, PREVIEW_FAN + 2) == 0, "v aralik disi");
}

/* --- Yaricap ve opaklik --- */
static void test_radius_alpha(void) {
  CHECK(near1(pvt_radius(0.0f), 1.0f), "exp(0) = 1");
  CHECK(near1(pvt_radius(2.0f), expf(2.0f)), "exp(2)");
  CHECK(pvt_radius(-10.0f) == 0.2f, "alt sinir 0.2 (%g)", pvt_radius(-10.0f));
  CHECK(pvt_radius(10.0f) == 1000.0f, "ust sinir 1000 (%g)", pvt_radius(10.0f));
  CHECK(pvt_alpha(0.5f) == 0.5f && pvt_alpha(-1.0f) == 0.0f && pvt_alpha(3.0f) == 1.0f, "opaklik [0,1]");
  CHECK(pvt_wanted(0) == 1 && pvt_wanted(1) == 0, "boya acik, silgi kapali");
}

/* --- Birakma yetisme plani --- */
static void line10(void) {
  int i;
  do_reset();
  for (i = 0; i < 10; i++) do_push((float)(i * 10), 0.0f, 0.1f * (float)i, 0.01 * i);
}

static void test_catch(void) {
  int rel, i;
  line10();
  do_advance(90.0f, 0.0f);
  rel = pvt_plan(PV, 90.0f, 0.0f, 90.0f, 0.0f);
  CHECK(rel == 0 && g_plan.n == 0, "S = birakma: plan bos (release=%d n=%d)", rel, g_plan.n);
  rel = pvt_plan(PV, 90.0f, 0.0f, 90.05f, 0.0f);
  CHECK(rel == 0 && g_plan.n == 0, "S ~ birakma (0.05): plan bos");
  line10();
  do_advance(40.0f, 0.0f);
  rel = pvt_plan(PV, 40.0f, 0.0f, 90.0f, 0.0f);
  CHECK(g_plan.start == 5 && g_plan.n == 5 && rel == 0, "kuyruk: start=%d n=%d release=%d", g_plan.start, g_plan.n, rel);
  for (i = 0; i < 5; i++) {
    CHECK(pvt_catch(PV, 40.0f, 0.0f, i) == 1, "catch %d", i);
    CHECK(g_sample.x == (float)((5 + i) * 10) && g_sample.y == 0.0f, "ornek %d konumu", i);
    CHECK(near1(g_sample.p, 0.1f * (float)(5 + i)), "ornek %d basinci", i);
    CHECK(fabs(g_sample.t - 0.01 * (5 + i)) < 1e-12 && fabs(g_sample.dt - 0.01) < 1e-9, "ornek %d zaman/dt (%g, %g)", i, g_sample.t, g_sample.dt);
  }
  rel = pvt_plan(PV, 40.0f, 0.0f, 95.0f, 0.0f);
  CHECK(rel == 1 && g_plan.n == 5, "birakma farkli: release=%d n=%d", rel, g_plan.n);
  pvt_release(PV, 95.0f, 0.0f, 0.5);
  CHECK(g_sample.x == 95.0f && near1(g_sample.p, 0.9f) && g_sample.t == 0.5 && fabs(g_sample.dt - (0.5 - 0.09)) < 1e-9,
        "birakma ornegi: p=%g dt=%g", g_sample.p, g_sample.dt);
  line10();
  do_advance(90.0f, 0.0f);
  rel = pvt_plan(PV, 90.0f, 0.0f, 120.0f, 0.0f);
  CHECK(rel == 1 && g_plan.n == 0, "kuyruk bos, birakma var: release=%d n=%d", rel, g_plan.n);
  line10();
  do_advance(87.0f, 0.0f);
  rel = pvt_plan(PV, 87.0f, 0.0f, 90.0f, 0.0f);
  CHECK(rel == 1 && g_plan.n == 0, "S son noktanin gerisinde, kuyruk bos: release gerekli (release=%d n=%d)", rel, g_plan.n);
  do_reset();
  do_push(0.0f, 0.0f, 0.5f, 1.0);
  do_push(5.0f, 0.0f, 0.5f, 1.0);
  do_push(9.0f, 0.0f, 0.5f, 0.9);
  do_advance(0.0f, 0.0f);
  CHECK(pvt_path(PV, 0.0f, 0.0f) == 2, "yol 2");
  pvt_catch(PV, 0.0f, 0.0f, 0);
  CHECK(fabs(g_sample.dt - 0.0001) < 1e-12, "esit zaman: dt = 0.0001 (%g)", g_sample.dt);
  pvt_catch(PV, 0.0f, 0.0f, 1);
  CHECK(fabs(g_sample.dt - 0.0001) < 1e-12, "negatif zaman farki: dt = 0.0001 (%g)", g_sample.dt);
  pvt_release(PV, 9.0f, 0.0f, 0.9);
  CHECK(fabs(g_sample.dt - 0.0001) < 1e-12, "birakma esit zaman: dt = 0.0001");
  do_reset();
  rel = pvt_plan(PV, 1.0f, 1.0f, 50.0f, 50.0f);
  CHECK(rel == 1 && g_plan.n == 0, "bos halka: birakma gonderilir");
}

int main(void) {
  PV = preview_new();
  CHECK(PV != NULL, "preview_new");
  test_ring_wrap();
  test_cursor_wrap();
  test_lag_between();
  test_ties();
  test_random_cursor();
  test_self_crossing();
  test_quad();
  test_quad_random();
  test_fan();
  test_radius_alpha();
  test_catch();
  preview_free(PV);
  fprintf(stderr, "preview_tests: total=%ld fail=%ld\n", g_total, g_fail);
  return g_fail == 0 ? 0 : 1;
}
