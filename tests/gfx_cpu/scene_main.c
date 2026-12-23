/* tests/gfx_cpu/scene_main.c
 * CPU arka ucunun kare muhasebesi, tuval birlestiricisi ve arayuz tarayicisi (ATS yuzu scene_glue.dats). Iddialar:
 *   1. ARTIMLI = TAM: rastgele dab, geri al, pan, yakinlastirma, dock ve arayuz karelerinde yalniz degisen dikdortgenleri
 *      gonderilen pencere, ayni karenin bastan birlestirilmis hali ile BIT BIT aynidir (kirli dikdortgen hicbir pikseli
 *      atlamaz; gonderim hatasi sonraki karede onarilir).
 *   2. Birlestirici cift duyarlikli cift dogrusal referanstan en cok 1.5/255 sapar; tile dikislerinde bosluk ve cift
 *      karisim yoktur.
 *   4. Bellek yetmezligi: halkanin icindeki tile'lar bellek ISTEMEDEN kurulur; basarisiz istek hicbir seyi degistirmez,
 *      sonraki istek kaldigi yerden surer; goruntu ayrilamazsa eskisi kullanilir. calloc baglayici --wrap ile sarilidir.
 *   3. Tarayici: ortak kenarli ucgenler her pikseli tam bir kez boyar; kapsama kenardan 0.01 pikselden uzak her pikselde
 *      cift duyarlikli icerme testiyle aynidir; renk araya girmesi referanstan en cok 1.5/255 sapar.
 * Son satir (stderr): `gfx_cpu_scene: total=N fail=0`. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct Gfx Gfx;
Gfx *scn_new(void);
void scn_free(Gfx *g);
uint8_t *scn_frame(Gfx *g);
/* cpu_store.dats: bellek isteyen kabuk (kanit parametreleri C'de yoktur) */
int gfx_tile_reserve(int n, Gfx *g);
int gfx_tile_create(int t, int need, Gfx *g);
typedef struct Undo Undo;
int gfx_undo_fit(Undo *u, int n);
Undo *scn_undo_new(void);
void scn_undo_free(Undo *u);
int scn_undo_count(Undo *u);
void *gfx_resize(int w, int h, Gfx *g); /* SurfaceFate: 0 hazir, 1 ilk kez yetmedi, 2 hala yetmiyor */
void scn_dab(Gfx *g, int t, int tx, int ty, int erase, float x, float y, float r, float cr, float cg, float cb, float opq);
void scn_patch(Gfx *g, Undo *u, int swap, int slot, int t, int bx, int by);
void scn_open(Gfx *g, int vx, int w, int h, float cx, float cy, float zoom, float bg);
void scn_tile(Gfx *g, int t, int tx, int ty);
void scn_compose(Gfx *g, int w, int h, float scale);
void scn_ui(Gfx *g, int tag, int k, float x0, float y0, float x1, float y1, float r, float gg, float b, float a);
void scn_dock(Gfx *g, int px0, int px1, int ph, int w);
void scn_expose(Gfx *g);
void scn_send(Gfx *g, int ok);
void scnc_send(int x0, int x1, int y0, int y1);

#define STRIDE ((size_t)g_w * 4)
#define MAXW 700
#define MAXH 500
static int g_total, g_fail;
static uint8_t g_win[MAXH][MAXW * 4];
static uint8_t *g_frame;
static int g_w, g_h; /* goruntu boyutu */
static int g_drop;
static long g_sent, g_full;

static void check(int ok, const char *what, int k) {
  g_total++;
  if (!ok && ++g_fail < 30) fprintf(stderr, "FAIL #%d: %s\n", k, what);
}

void scnc_send(int x0, int x1, int y0, int y1) {
  if (g_drop) return;
  for (int y = y0; y < y1 && y < MAXH; y++)
    if (x0 < x1) memcpy(g_win[y] + x0 * 4, g_frame + (size_t)y * STRIDE + (size_t)x0 * 4, (size_t)(x1 - x0) * 4);
  if (x0 < x1 && y0 < y1) g_sent += (long)(x1 - x0) * (y1 - y0);
}

static uint32_t rng = 777;
static uint32_t rnd(void) { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
static int ri(int lo, int hi) { return lo + (int)(rnd() % (uint32_t)(hi - lo + 1)); }
static float rf(float lo, float hi) { return lo + (hi - lo) * (float)(rnd() % 100000) / 100000.0f; }

/* --- calloc sarmalayicisi (-Wl,--wrap=calloc): g_ok_left istek sonra NULL doner (-1: hep basarili) --- */
void *__real_calloc(size_t n, size_t sz);
void *__wrap_calloc(size_t n, size_t sz);
static int g_ok_left = -1, g_asked;
void *__wrap_calloc(size_t n, size_t sz) {
  g_asked++;
  if (g_ok_left == 0) return NULL;
  if (g_ok_left > 0) g_ok_left--;
  return __real_calloc(n, sz);
}

/* Goruntu w x h olur (kabugun kare basindaki adimi). */
static void fit(Gfx *g, int w, int h) {
  check((intptr_t)gfx_resize(w, h, g) == 0, "goruntu boyutu", w * 10000 + h);
  g_frame = scn_frame(g); g_w = w; g_h = h;
}

/* --- 1. artimli = tam --- */
typedef struct { int vx, w, h, winw, dock, ui; float cx, cy, zoom, scale; } View;
#define NT 9 /* tile (i % 3 - 1, i / 3 - 1) */

static void overlay(Gfx *g, const View *v, uint32_t seed) {
  uint32_t keep = rng;
  rng = seed | 1;
  if (v->dock) {
    scn_ui(g, 0, 0, (float)(v->vx + v->w), 0, (float)v->winw, (float)v->h, 0.1f, 0.2f, 0.3f, 1);
    scn_ui(g, 1, 0, (float)(v->vx + v->w), 5, (float)v->winw, 40, 1, 1, 1, 0.5f);
  }
  for (int k = 0; k < v->ui; k++) {
    float x = rf(0, 600), y = rf(0, 400);
    scn_ui(g, (int)(rnd() % 2), 0, x, y, x + rf(0, 90), y + rf(0, 60), rf(0, 1), rf(0, 1), rf(0, 1), rf(0, 1));
    scn_ui(g, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0);
    for (int i = 0; i < 6; i++) scn_ui(g, 3, 0, x + 30 * cosf((float)i), y + 30 * sinf((float)i), 0, 0, 1, rf(0, 1), 0, 0.6f);
    scn_ui(g, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  }
  rng = keep;
}

static void frame(Gfx *g, const View *v, int n, uint32_t seed) {
  scn_open(g, v->vx, v->w, v->h, v->cx, v->cy, v->zoom, 0.07f);
  for (int t = 0; t < n; t++) scn_tile(g, t, t % 3 - 1, t / 3 - 1);
  scn_compose(g, v->winw, v->h, v->scale);
  overlay(g, v, seed);
}

static void incremental(Gfx *g) {
  static uint8_t snap[MAXH][MAXW * 4];
  View v = {0, 500, 400, 700, 1, 0, 100, 80, 1, 1};
  Undo *u = scn_undo_new();
  int n = 0, hist[64][3], nh = 0;
  uint32_t seed = 5;
  for (int k = 0; k < 500; k++) {
    if (n < NT && k % 6 == 0) { check(gfx_tile_create(n, 1, g) == 1, "tile kurulur", k); n++; }
    if (k % 25 == 24) { /* pencere boyutu degisir: icerik (dock yedegi dahil) yeni goruntude ayni olmalidir */
      int w = ri(600, MAXW), h = ri(480, MAXH);
      fit(g, w, h);
      v.winw = w; if (!v.dock) v.w = w - v.vx;
    }
    int op = ri(0, 15);
    if (op > 11) op = 7;
    if (op <= 5)
      for (int i = ri(1, 4); i > 0; i--) {
        float x = (rf(-20, 520) - v.cx) / v.zoom, y = (rf(-20, 420) - v.cy) / v.zoom, r = rf(0.5f, 40) / v.zoom;
        if (r > 200) r = 200;
        int e = ri(0, 3) == 0;
        float a = rf(0, 1), b = rf(0, 1), c = rf(0, 1), q = rf(0.1f, 1);
        for (int t = 0; t < n; t++) scn_dab(g, t, t % 3 - 1, t / 3 - 1, e, x, y, r, a, b, c, q);
      }
    else if (op == 6 && n > 4) {
      /* tile 4 = (0, 0): bloklar gorunen bolgede ve boyalidir; kaydet, ustunu boya, sonraki karelerde takas et */
      for (int i = 0; i < 6; i++, nh++) {
        int *q = hist[nh % 64];
        q[0] = 4; q[1] = ri(0, 6); q[2] = ri(9, 15);
        scn_patch(g, u, 0, nh % 64, q[0], q[1], q[2]);
        scn_dab(g, 4, 0, 0, 0, (float)q[1] * 64 + 32, 1024 - ((float)q[2] * 64 + 32), 90, rf(0, 1), rf(0, 1), rf(0, 1), 1);
      }
    } else if (op == 7 && nh) {
      int i = ri(0, (nh < 64 ? nh : 64) - 1);
      scn_patch(g, u, 1, i, hist[i][0], hist[i][1], hist[i][2]);
    } else if (op == 8) { v.cx += rf(-60, 60); v.cy += (float)ri(-40, 40); }
    else if (op == 9) { static const float z[] = {1, 1, 0.31f, 1.7f, 6.3f, 0.05f, 33}; v.zoom = z[ri(0, 6)]; v.cx = rf(-900, 300); v.cy = rf(-900, 300); if (v.zoom == 1) v.cx = floorf(v.cx), v.cy = floorf(v.cy); }
    else if (op == 10) { v.dock ^= 1; v.vx = v.dock && ri(0, 1) ? 100 : 0; v.w = v.dock ? 500 : v.winw - v.vx; v.h = ri(200, 480); }
    else v.ui = ri(0, 4);
    if (ri(0, 2) == 0) seed = rnd();
    g_drop = k % 17 == 5; /* gonderim basarisiz: pencere eski kalir, sonraki kare onarir */
    frame(g, &v, n, seed);
    long before = g_sent;
    scn_send(g, !g_drop);
    if (g_drop) continue;
    if (g_sent - before >= (long)v.winw * v.h) g_full++;
    for (int y = 0; y < v.h; y++) memcpy(snap[y], g_win[y], (size_t)v.winw * 4);
    /* ayni kare bastan */
    scn_expose(g);
    frame(g, &v, n, seed);
    int bad = 0;
    for (int y = 0; y < v.h; y++) bad += memcmp(snap[y], g_frame + (size_t)y * STRIDE, (size_t)v.winw * 4) != 0;
    check(bad == 0, "artimli kare tam kareden farkli", k);
    scn_send(g, 1);
  }
  check(g_full * 2 < 500, "karelerin cogu artimli gonderilir", (int)g_full);
  scn_undo_free(u);
}

/* --- 2. birlestirici --- */
static uint8_t t_px[3][1024][1024][4]; /* tile'larin zoom 1 kopyasi (saydam zemin: iki arka planla cozulur) */

static void compose_ref(Gfx *g) {
  /* tile 0..1 (tx -1, 0; ty -1) icerigi: yumusak renkler; zoom 1'de okunan ekran referans tekselidir (bg = 0.07) */
  static const float zs[] = {1, 1.37f, 3.9f, 0.5f, 0.83f, 12};
  double worst = 0;
  int seams = 0;
  (void)t_px;
  /* opak tek renk iki komsu tile: dikis pikselleri de tek kaynaktan gelmelidir */
  for (int i = 0; i < 40; i++)
    for (int t = 0; t < 2; t++) scn_dab(g, t, t - 1, -1, 0, 0, -512, 4000, 1, 0.5f, 0, 1);
  for (int z = 0; z < 6; z++)
    for (int s = 0; s < 6; s++) {
      View v = {0, 500, 400, 500, 0, 0, 250 + rf(-1, 1) * (float)(s > 0), 512 * zs[z] + 200 + rf(-1, 1), zs[z], 1};
      frame(g, &v, 2, 1);
      scn_send(g, 1);
      for (int y = 0; y < 400; y++) {
        double wy = (y + 0.5 - (double)v.cy) / (double)v.zoom;
        if (wy > -8 || wy < -1016) continue;
        for (int x = 0; x < 500; x++) {
          double wx = (x + 0.5 - (double)v.cx) / (double)v.zoom;
          if (wx < -1016 || wx > 1016) continue;
          const uint8_t *p = g_frame + (size_t)y * STRIDE + (size_t)x * 4;
          seams += !(p[2] == 255 && abs(p[1] - 128) <= 1 && p[0] == 0);
        }
      }
    }
  check(seams == 0, "opak komsu tile'larin dikisinde bosluk ya da cift karisim", seams);
  /* degisken icerik: silgi ve renkli dab'lar, zoom 1 ekrandan okunan teksellerle ikidogrusal referans (opak zemin) */
  for (int i = 0; i < 60; i++) {
    float x = rf(-300, 300), y = rf(-700, -300), r = rf(5, 60), a = rf(0, 1), b = rf(0, 1), c = rf(0, 1);
    for (int t = 0; t < 2; t++) scn_dab(g, t, t - 1, -1, 0, x, y, r, a, b, c, 0.8f);
  }
  View one = {0, 700, 500, 700, 0, 0, 350, 750, 1, 1};
  static uint8_t ref[500][700][4];
  frame(g, &one, 2, 1);
  scn_send(g, 1);
  for (int y = 0; y < 500; y++) memcpy(ref[y], g_frame + (size_t)y * STRIDE, sizeof ref[y]);
  for (int z = 1; z < 6; z++) {
    double zm = (double)zs[z];
    View v = {0, 500, 400, 500, 0, 0, (float)(250 - 100 * zm), (float)(200 + 500 * zm), zs[z], 1};
    frame(g, &v, 2, 1);
    scn_send(g, 1);
    for (int y = 0; y < 400; y++)
      for (int x = 0; x < 500; x++) {
        double u = (x + 0.5 - (double)v.cx) / (double)v.zoom, w = (y + 0.5 - (double)v.cy) / (double)v.zoom;
        double tx = u - 0.5, ty = w - 0.5;
        if (u < 2 || u > 345 || w < -740 || w > -260) continue; /* tek tile ici ve referans icinde */
        double kx = floor(tx * 256 + 1e-4) / 256, fy = floor((-ty) * 256 + 1e-4) / 256; /* satir FBO'da ters */
        int ix = (int)floor(kx), iy = (int)floor(-fy);
        double ax = kx - ix, ay = -fy - iy;
        for (int c = 0; c < 3; c++) {
          int X = ix + 350, Y = iy + 750;
          double e = (ref[Y][X][c] * (1 - ax) + ref[Y][X + 1][c] * ax) * (1 - ay) +
                     (ref[Y + 1][X][c] * (1 - ax) + ref[Y + 1][X + 1][c] * ax) * ay;
          worst = fmax(worst, fabs(e - g_frame[(size_t)y * STRIDE + (size_t)x * 4 + (size_t)c]));
        }
      }
  }
  fprintf(stderr, "birlestirici en buyuk fark %.3f\n", worst);
  check(worst <= 1.5, "cift dogrusal ornekleme referanstan sapti", (int)(worst * 1000));
}

/* --- 3. tarayici --- */
static double cross(const float *a, const float *b, double x, double y) {
  return ((double)b[0] - (double)a[0]) * (y - (double)a[1]) - ((double)b[1] - (double)a[1]) * (x - (double)a[0]);
}

static void raster(Gfx *g) {
  View v = {0, 300, 300, 300, 0, 0, 5000, 5000, 1, 1}; /* tile gorunmez: zemin tek renk */
  long wrong = 0, twice = 0;
  for (int k = 0; k < 1500; k++) {
    float p[12][2];
    int n = ri(3, 10), grid = k % 3;
    float cx = rf(-20, 320), cy = rf(-20, 320), r = rf(0.5f, 160);
    for (int i = 0; i < n; i++) {
      double a = 2 * 3.14159265358979 * (i + (double)rf(0, 0.6f)) / n;
      p[i][0] = cx + r * (float)cos(a);
      p[i][1] = cy + r * (float)sin(a);
      if (grid == 0) p[i][0] = roundf(p[i][0]) + 0.5f, p[i][1] = roundf(p[i][1]) + 0.5f; /* koseler piksel merkezinde */
      if (grid == 1) p[i][0] = roundf(p[i][0]), p[i][1] = roundf(p[i][1]);
    }
    int convex = 1; /* yuvarlanmis koseler cokgeni bozabilir: o zaman ucgenler gercekten ust uste biner */
    for (int i = 0; i < n; i++)
      for (int j = 0; j < n; j++) convex &= cross(p[i], p[(i + 1) % n], (double)p[j][0], (double)p[j][1]) >= 0;
    int prim = k % 2 ? 2 : 3; /* yelpaze ya da ucgenler (ortak kosegenli) */
    frame(g, &v, 0, 1);
    uint8_t bg[4];
    memcpy(bg, g_frame, 4);
    scn_ui(g, 2, prim, 0, 0, 0, 0, 0, 0, 0, 0);
    if (prim == 2) for (int i = 0; i < n; i++) scn_ui(g, 3, 0, p[i][0], p[i][1], 0, 0, 1, 1, 1, 0.5f);
    else
      for (int i = 1; i + 1 < n; i++) {
        int o[3] = {0, i, i + 1};
        for (int j = 0; j < 3; j++) { int q = o[(j + i) % 3]; scn_ui(g, 3, 0, p[q][0], p[q][1], 0, 0, 1, 1, 1, 0.5f); }
      }
    scn_ui(g, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0);
    int once = (int)floor(255 * 0.5 + bg[1] * 0.5 + 0.5);
    for (int y = 0; y < 300; y++)
      for (int x = 0; x < 300; x++) {
        int c = g_frame[(size_t)y * STRIDE + (size_t)x * 4 + 1], hit = c != bg[1];
        if (convex && hit && abs(c - once) > 1) twice++;
        if (grid != 2) continue;
        double lo = 1e9;
        for (int i = 0; i < n; i++) {
          const float *a = p[i], *b = p[(i + 1) % n];
          double len = hypot((double)b[0] - (double)a[0], (double)b[1] - (double)a[1]);
          double d = len > 0 ? cross(a, b, x + 0.5, y + 0.5) / len : 1e9;
          lo = fmin(lo, d);
        }
        if (convex && fabs(lo) > 0.01 && (lo > 0) != hit) wrong++;
      }
    scn_send(g, 1);
  }
  check(twice == 0, "ortak kenarda cift karisim", (int)twice);
  check(wrong == 0, "kapsama icerme testinden farkli", (int)wrong);
  /* renk gecisi: iki ucgenli dortgen, renk yalniz x'e bagli */
  frame(g, &v, 0, 1);
  scn_ui(g, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  scn_ui(g, 3, 0, 20, 20, 0, 0, 1, 0, 0.5f, 1); scn_ui(g, 3, 0, 260, 20, 0, 0, 0, 1, 0.5f, 1);
  scn_ui(g, 3, 0, 260, 200, 0, 0, 0, 1, 0.5f, 1); scn_ui(g, 3, 0, 20, 200, 0, 0, 1, 0, 0.5f, 1);
  scn_ui(g, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  double w = 0;
  for (int y = 20; y < 200; y++)
    for (int x = 20; x < 260; x++) {
      const uint8_t *p = g_frame + (size_t)y * STRIDE + (size_t)x * 4;
      double t = (x + 0.5 - 20) / 240;
      w = fmax(w, fmax(fabs(p[2] - 255 * (1 - t)), fmax(fabs(p[1] - 255 * t), fabs(p[0] - 127.5))));
    }
  check(w <= 0.6, "renk araya girmesi", (int)(w * 1000));
  scn_send(g, 1);
}

/* --- 4. bellek yetmezligi --- */
static void memory(void) {
  Gfx *g = scn_new();
  g_asked = 0;
  check(gfx_tile_reserve(9, g) == 1 && g_asked == 9, "yedek: bir kare ve sekiz komsusu", g_asked);
  g_ok_left = 0;
  for (int t = 0; t < 9; t++) check(gfx_tile_create(t, 9 - t, g) == 1, "halkadaki tile bellek yokken kurulur", t);
  check(g_asked == 9, "halkadaki tile bellek istemez", g_asked);
  check(gfx_tile_create(9, 1, g) == 0, "bellek yokken halka disi tile reddedilir", 0);
  check(gfx_tile_reserve(4, g) == 0, "bellek yokken yedek kurulamaz", 0);
  g_ok_left = 3;
  check(gfx_tile_reserve(9, g) == 0, "yarim kalan yedek", 0);
  g_ok_left = -1; g_asked = 0;
  check(gfx_tile_reserve(9, g) == 1 && g_asked == 6, "sonraki istek kaldigi yerden surer", g_asked);
  check(gfx_tile_create(9, 10, g) == 1 && g_asked == 7, "halka disi tile: halkanin yedegi tam kalir", g_asked);
  check(gfx_tile_reserve(9, g) == 1 && g_asked == 7, "yedek zaten tam", g_asked);
  /* geri al parcalari */
  Undo *u = scn_undo_new();
  check(scn_undo_count(u) == 1, "ilk parca acilista", 0);
  g_ok_left = 0;
  check(gfx_undo_fit(u, 2) == 0 && scn_undo_count(u) == 1, "parca gelmedi: havuz ayni", 0);
  g_ok_left = -1; g_asked = 0;
  for (int k = 2; k < 5; k++) check(gfx_undo_fit(u, k) == 1 && scn_undo_count(u) == k, "parca geldi", k);
  check(gfx_undo_fit(u, 3) == 1 && g_asked == 3, "eldeki parca yeniden istenmez", g_asked);
  scn_undo_free(u);
  /* goruntu: ilk ya da ikinci dizi gelmezse eskisi kalir ve calisir */
  fit(g, 40, 30);
  for (int k = 0; k < 2; k++) {
    g_ok_left = k;
    check((intptr_t)gfx_resize(80, 60, g) == 1 + k, "goruntu yetmedi: bir kez bildirilir", k);
    check(scn_frame(g) == g_frame, "eski goruntu kalir", k);
  }
  g_ok_left = -1;
  View v = {0, 80, 60, 80, 0, 2, 0, 0, 1, 1}; /* istenen boyut, eldeki goruntuden buyuk: tasan kisim cizilmez (ASan) */
  frame(g, &v, 9, 3);
  scn_dock(g, 0, 80, 60, 80);
  scn_expose(g);
  frame(g, &v, 9, 3);
  fit(g, 80, 60);
  frame(g, &v, 9, 3);
  g_ok_left = 0;
  check((intptr_t)gfx_resize(80, 60, g) == 0, "boyut ayniyken bellek istenmez", 0);
  check((intptr_t)gfx_resize(81, 60, g) == 1, "yeni tikaniklik yeniden bildirilir", 0);
  g_ok_left = -1;
  /* tavan: pencere tavandan buyukse goruntu 8192'de kalir */
  check((intptr_t)gfx_resize(20000, 2, g) == 0, "tavandan buyuk pencere", 0);
  check((intptr_t)gfx_resize(8192, 2, g) == 0 && (intptr_t)gfx_resize(-5, 0, g) == 0, "bos boyut", 0);
  scn_free(g);
}

int main(void) {
  memory();
  Gfx *g = scn_new();
  fit(g, MAXW, MAXH);
  incremental(g);
  fit(g, MAXW, MAXH);
  scn_expose(g);
  raster(g);
  scn_free(g);
  g = scn_new();
  g_drop = 0;
  fit(g, MAXW, MAXH);
  for (int t = 0; t < 2; t++) check(gfx_tile_create(t, 1, g) == 1, "tile kurulur", t);
  compose_ref(g);
  scn_free(g);
  fprintf(stderr, "gfx_cpu_scene: total=%d fail=%d\n", g_total, g_fail);
  return g_fail != 0;
}
