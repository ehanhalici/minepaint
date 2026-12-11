/* tests/canvas/canvas_trace.c
 * Canvas GL iz testi (tests/canvas/run.sh derler, kosar ve altin degerle karsilastirir).
 *
 * GERCEK canvas kabugu (src/canvas altindaki tum .dats: canvas, canvas_borrow, layer, gl_surface, stroke_queue, dab_driver ve
 * saf dosyalari) + gl/gl.dats + firca motoru + katalog + sys birimleri baglanir; libGL BAGLANMAZ, yerine kaydedici
 * GL (tests/canvas/gl_record.c) her GL cagrisini tam arguman bitleriyle stdout'a yazar. Bu dosya yalniz canvas'in
 * acik yuzunu (canvas/canvas.sats `cv_*`, canvas/canvas_view.sats olusturma) kullanir; senaryo deterministiktir:
 * boya/silgi, birden cok katalog fircasi ve ayari (elips, aci, sertlik 0, buyuk yaricap ile tile siniri gecisi),
 * pan (is_pan ve orta dugme), tekerlek yakinlastirmasi (iki uctaki kirpma dahil), farkli boyutlarda katman cizimi,
 * vurus kuyrugu (spline) uzerinden cizgiler ve uc girdiler (NaN / sonsuz / 1e9 koordinat, geri giden ve sifir
 * zaman, sifir/negatif basinc, dugmesiz hareket, iki kez basma, basmadan birakma).
 *
 * Iz satirlari: GL cagrilari (gl_record.c bicimi) ve `# <olay> ...` isaretleri (hangi API cagrisinin hangi GL
 * cagrilarini urettigi). Ayrinti degismeden kalmali: izin satir sayisi ve SHA-256'si tests/canvas/golden.txt ile
 * ayni olmali (altin deger, canvas'in saf cekirdek / GL kabugu ayrimindan ONCEKI agactan uretilmistir).
 * Son satir (stderr): `canvas_trace gl_calls=N` (sizinti denetimi surec sonunda LeakSanitizer'dir).
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "gl_record.h"

/* ext# yuzler (kanitlar C'de silinir; tutamaclar int, arenalar ptr, BrushGroup nullary datatype = etiket). */
void *brush_arena_new(void);
/* minepaint_brush_new: BrushId(n) = int; arena kapasitesi ATS tarafinda statik on kosuldur (bos arenada 0 < BRUSH_CAP). */
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void *canvas_arena_new(void *ba);
void canvas_arena_free(void *ca);
/* canvas_create: CanvasId(n) = int; havuz kapasitesi ve firca tutamaci ATS tarafinda statik on kosuldur. */
int canvas_create(int brush, void *ca);
void cv_history_init(void *ca); /* GL_IO kaniti silinir: yalniz arena */
void cv_render(int raw, int w, int h, void *ca);
void cv_on_wheel(int raw, int mx, int my, int dy, void *ca);
void cv_on_mouse_down(int raw, float mx, float my, int btn, int is_pan, float pressure, double now, void *ca);
void cv_on_mouse_move(int raw, float mx, float my, int btn, int is_pan, float pressure, double now, void *ca);
void cv_on_mouse_up(int raw, float mx, float my, int btn, int is_pan, void *ca);
void cv_set_brush_color(int raw, float r, float g, float b, void *ca);
void cv_set_brush_setting(int raw, int id, float v, void *ca);
void cv_apply_startup(int raw, void *ca);
void cv_apply_catalog_brush(int raw, void *g, int i, void *ca);
float cv_get_brush_setting(int raw, int id, void *ca);

#define DL(n) void n(void);
#include "canvas_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "canvas_dl.h"
#undef DL

/* setting_id.dats setting_ix */
enum { S_OPAQUE = 0, S_RADIUS_LOG = 3, S_HARDNESS = 4, S_DABS_ACTUAL = 8, S_SLOW_TRACKING = 31,
       S_ELLIPSE_RATIO = 56, S_ELLIPSE_ANGLE = 57 };

static int g_raw;
static void *g_ca;
static double g_now;

static void render(int w, int h) {
  printf("# render %d %d\n", w, h);
  cv_render(g_raw, w, h, g_ca);
}
static void down(float x, float y, int btn, int pan, float p) {
  printf("# down %a %a %d %d %a %a\n", x, y, btn, pan, p, g_now);
  cv_on_mouse_down(g_raw, x, y, btn, pan, p, g_now, g_ca);
}
static void move(float x, float y, int btn, int pan, float p) {
  printf("# move %a %a %d %d %a %a\n", x, y, btn, pan, p, g_now);
  cv_on_mouse_move(g_raw, x, y, btn, pan, p, g_now, g_ca);
}
static void up(float x, float y, int btn, int pan) {
  printf("# up %a %a %d %d\n", x, y, btn, pan);
  cv_on_mouse_up(g_raw, x, y, btn, pan, g_ca);
}
static void wheel(int x, int y, int dy) {
  printf("# wheel %d %d %d\n", x, y, dy);
  cv_on_wheel(g_raw, x, y, dy, g_ca);
}
static void setting(int id, float v) {
  printf("# setting %d %a\n", id, v);
  cv_set_brush_setting(g_raw, id, v, g_ca);
}

/* Bir vurus: basma, n hareket (zaman adimi dt), birakma. Basinc dizisi 0 (geri dusus 0.8) ve negatif deger icerir. */
static void stroke(int btn, int n, float x0, float y0, float dx, float dy, double dt) {
  int i;
  down(x0, y0, btn, 0, 0.5f);
  for (i = 1; i <= n; i++) {
    float p = (i % 9 == 0) ? 0.0f : (i % 13 == 0 ? -0.3f : 0.15f + 0.07f * (float)(i % 11));
    g_now += dt;
    move(x0 + dx * (float)i, y0 + dy * (float)i + 6.0f * sinf((float)i * 0.4f), btn, 0, p);
  }
  up(x0 + dx * (float)n, y0 + dy * (float)n, btn, 0);
}

static void pan(int btn, int is_pan, float x0, float y0, float dx, float dy, int n) {
  int i;
  down(x0, y0, btn, is_pan, 0.0f);
  for (i = 1; i <= n; i++) {
    g_now += 0.01;
    move(x0 + dx * (float)i, y0 + dy * (float)i, btn, is_pan, 0.0f);
  }
  up(x0 + dx * (float)n, y0 + dy * (float)n, btn, is_pan);
}

static void edge_inputs(void) {
  float nan = nanf(""), inf = (float)INFINITY;
  printf("# edge\n");
  /* dugmesiz hareket, basmadan birakma */
  move(10.0f, 10.0f, 0, 0, 0.5f);
  up(10.0f, 10.0f, 1, 0);
  /* NaN / sonsuz / dev koordinat */
  down(100.0f, 100.0f, 1, 0, 0.5f);
  g_now += 0.016; move(nan, 120.0f, 1, 0, 0.5f);
  g_now += 0.016; move(130.0f, nan, 1, 0, 0.5f);
  g_now += 0.016; move(140.0f, 140.0f, 1, 0, nan);
  g_now += 0.016; move(inf, 150.0f, 1, 0, 0.5f);
  g_now += 0.016; move(160.0f, 160.0f, 1, 0, 0.5f);
  g_now += 0.016; move(170.0f, 165.0f, 1, 0, 0.5f);
  up(170.0f, 165.0f, 1, 0);
  down(1e9f, 1e9f, 1, 0, 0.5f);
  g_now += 0.016; move(1e9f + 64.0f, 1e9f, 1, 0, 0.5f);
  g_now += 0.016; move(1e9f + 128.0f, 1e9f, 1, 0, 0.5f);
  g_now += 0.016; move(1e9f + 192.0f, 1e9f, 1, 0, 0.5f);
  up(1e9f, 1e9f, 1, 0);
  /* negatif dunya koordinati (negatif tile), geri giden ve sifir zaman */
  down(-30.0f, -40.0f, 1, 0, 0.7f);
  g_now += 0.016; move(-50.0f, -45.0f, 1, 0, 0.7f);
  g_now -= 0.050; move(-70.0f, -60.0f, 1, 0, 0.7f);
  move(-90.0f, -70.0f, 1, 0, 0.7f);
  g_now += 0.020; move(-110.0f, -90.0f, 1, 0, 0.7f);
  g_now += 0.020; move(-130.0f, -95.0f, 1, 0, 0.7f);
  up(-130.0f, -95.0f, 1, 0);
  /* iki kez basma (onceki kuyruk birakilir), silgiyle bos bolge */
  down(200.0f, 200.0f, 1, 0, 0.5f);
  g_now += 0.016; move(210.0f, 205.0f, 1, 0, 0.5f);
  down(220.0f, 210.0f, 3, 0, 0.5f);
  g_now += 0.016; move(5000.0f, 5000.0f, 3, 0, 0.5f);
  g_now += 0.016; move(5010.0f, 5004.0f, 3, 0, 0.5f);
  g_now += 0.016; move(5020.0f, 5008.0f, 3, 0, 0.5f);
  g_now += 0.016; move(5030.0f, 5012.0f, 3, 0, 0.5f);
  up(5030.0f, 5012.0f, 3, 0);
  /* uzun ara (> 5 sn): motor yeniden baslar */
  down(300.0f, 300.0f, 1, 0, 0.5f);
  g_now += 0.016; move(310.0f, 300.0f, 1, 0, 0.5f);
  g_now += 6.0; move(320.0f, 300.0f, 1, 0, 0.5f);
  g_now += 0.016; move(330.0f, 305.0f, 1, 0, 0.5f);
  g_now += 0.016; move(340.0f, 310.0f, 1, 0, 0.5f);
  g_now += 0.016; move(350.0f, 315.0f, 1, 0, 0.5f);
  up(350.0f, 315.0f, 1, 0);
}

/* Katman dolulugu: en kucuk yakinlastirmada (0.02) dev ve seyrek dab'li firca ile MAX_TILES (4096) tile'i asacak
   kadar alan boyanir; sonra dolu katmanda boya (tile olusturulmaz) ve silgi, ve genis gorunumde cizim. */
static void fill_layer(void) {
  int i, row;
  printf("# fill\n");
  cv_apply_startup(g_raw, g_ca);
  setting(S_RADIUS_LOG, 6.9f);
  setting(S_DABS_ACTUAL, 0.2f);
  setting(7, 0.0f);
  setting(9, 0.0f);
  for (i = 0; i < 80; i++) wheel(0, 0, 1);
  for (row = 0; row < 64; row++) {
    float y = 2.0f + 61.0f * (float)row;
    down(0.0f, y, 1, 0, 0.5f);
    for (i = 1; i <= 14; i++) {
      g_now += 0.016;
      move(100.0f * (float)i, y, 1, 0, 0.5f);
    }
    up(1400.0f, y, 1, 0);
  }
  render(1400, 1400);
  stroke(1, 6, 1500.0f, 1500.0f, 20.0f, 0.0f, 0.016);
  stroke(3, 6, 100.0f, 100.0f, 20.0f, 3.0f, 0.016);
  render(800, 600);
}

int main(void) {
  void *ba;
  int b, brush, c, g, i;
#define DL(n) n();
#include "canvas_dl.h"
#undef DL
  g_now = 100.0;
  ba = brush_arena_new();
  b = minepaint_brush_new(ba);
  minepaint_brush_apply_startup(b, ba);
  brush = b; /* tutamac tipte yasayan firca: stash/claim yok */
  g_ca = canvas_arena_new(ba);
  c = canvas_create(brush, g_ca);
  g_raw = c;
  cv_history_init(g_ca); /* geri al GPU havuzu (acilista bir kez): 5 doku + 5 FBO */

  render(800, 600);
  stroke(1, 40, 100.0f, 120.0f, 9.0f, 2.0f, 0.012);
  render(800, 600);
  stroke(3, 25, 120.0f, 100.0f, 7.0f, 3.0f, 0.009);
  render(800, 600);

  /* yakinlastirma: imlec altindaki nokta sabit */
  for (i = 0; i < 3; i++) wheel(300, 200, -1);
  render(1024, 700);
  stroke(1, 20, 250.0f, 250.0f, 6.0f, -3.0f, 0.016);
  for (i = 0; i < 5; i++) wheel(500, 100, 1);
  render(640, 480);
  for (i = 0; i < 40; i++) wheel(10, 20, -1); /* ust kirpma 50 */
  render(640, 480);
  stroke(1, 6, 100.0f, 100.0f, 4.0f, 1.0f, 0.016);
  for (i = 0; i < 60; i++) wheel(600, 400, 1); /* alt kirpma 0.02 */
  render(1280, 800);
  stroke(1, 6, 400.0f, 300.0f, 1.0f, 0.5f, 0.016);
  for (i = 0; i < 50; i++) wheel(400, 300, -1);
  for (i = 0; i < 26; i++) wheel(400, 300, 1);
  render(800, 600);

  /* pan: is_pan ve orta dugme; sonra cizim */
  pan(1, 1, 400.0f, 300.0f, 13.0f, -7.0f, 10);
  pan(2, 0, 300.0f, 300.0f, -20.0f, 9.0f, 8);
  render(800, 600);
  stroke(1, 15, 50.0f, 50.0f, 10.0f, 10.0f, 0.02);
  render(800, 600);

  /* ayarlar: elips + aci (glRotatef/glScalef yollari), sertlik 0, buyuk yaricap tile sinirinda */
  cv_set_brush_color(g_raw, 0.9f, 0.2f, 0.1f, g_ca);
  setting(S_ELLIPSE_RATIO, 3.0f);
  setting(S_ELLIPSE_ANGLE, 45.0f);
  stroke(1, 12, 300.0f, 400.0f, 8.0f, 0.0f, 0.016);
  setting(S_ELLIPSE_RATIO, 1.0f);
  setting(S_HARDNESS, 0.0f);
  stroke(1, 10, 200.0f, 450.0f, 8.0f, 2.0f, 0.016);
  setting(S_HARDNESS, 0.8f);
  setting(S_RADIUS_LOG, 4.0f);
  wheel(400, 300, 1);
  wheel(400, 300, 1);
  render(800, 600);
  stroke(1, 12, 100.0f, 250.0f, 30.0f, 4.0f, 0.03);
  stroke(3, 8, 150.0f, 260.0f, 25.0f, 2.0f, 0.03);
  printf("# get %a\n", cv_get_brush_setting(g_raw, S_RADIUS_LOG, g_ca));
  render(800, 600);
  cv_apply_startup(g_raw, g_ca);
  render(1000, 700);

  /* katalog fircalari: her grubun ilk iki fircasi, boya ve silgi */
  for (g = 0; g < 8; g++) {
    if (g == 3) continue; /* favoriler: bos set */
    for (i = 0; i < 2; i++) {
      printf("# catalog %d %d\n", g, i);
      cv_apply_catalog_brush(g_raw, (void *)(intptr_t)g, i, g_ca);
      cv_set_brush_color(g_raw, 0.1f * (float)g, 0.5f, 1.0f - 0.1f * (float)i, g_ca);
      stroke(((g + i) % 3 == 2) ? 3 : 1, 8, 80.0f + 20.0f * (float)g, 80.0f + 30.0f * (float)i, 11.0f, 5.0f, 0.014);
    }
    render(800, 600);
  }

  cv_apply_startup(g_raw, g_ca);
  edge_inputs();
  render(800, 600);
  pan(1, 1, 400.0f, 300.0f, 200.0f, 150.0f, 6);
  render(800, 600);
  render(1, 1);
  render(3000, 2000);
  fill_layer();

  canvas_arena_free(g_ca);
  fflush(stdout);
  fprintf(stderr, "canvas_trace gl_calls=%ld\n", gl_record_calls);
  return 0;
}
