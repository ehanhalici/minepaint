/* tests/canvas/canvas_trace.c
 * Canvas GL iz testi (tests/canvas/run.sh derler, kosar ve altin degerle karsilastirir).
 *
 * GERCEK canvas kabugu (src/canvas altindaki tum .dats: canvas, canvas_borrow, layer, dab_surface, stroke_queue, dab_driver ve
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
#include <GL/gl.h> /* GL_ONE, GL_ONE_MINUS_SRC_ALPHA (dikis/karisim iddiasi) */

#include "gl_record.h"

/* ext# yuzler (kanitlar C'de silinir; tutamaclar int, arenalar ptr, BrushGroup nullary datatype = etiket). */
void *brush_arena_new(void);
/* minepaint_brush_new: BrushId(n) = int; arena kapasitesi ATS tarafinda statik on kosuldur (bos arenada 0 < BRUSH_CAP). */
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void *canvas_arena_new(void *ba);
void canvas_arena_free(void *ca);
/* cizim ara katmani (gfx/gfx.sats; GFX_IO kaniti silinir) */
void *gfx_new(void);
void gfx_free(void *g);
void gfx_init(void *g);
/* canvas_create: CanvasId(n) = int; havuz kapasitesi ve firca tutamaci ATS tarafinda statik on kosuldur. */
int canvas_create(int brush, void *ca);
void cv_undo(int raw, void *ca, void *gfx);
void cv_redo(int raw, void *ca, void *gfx);
void cv_render(int raw, int w, int h, void *ca, void *gfx);
void cv_on_wheel(int raw, int mx, int my, int dy, void *ca);
void cv_on_mouse_down(int raw, float mx, float my, void *g, float pressure, double now, void *ca, void *gfx);
void cv_on_mouse_move(int raw, float mx, float my, void *g, float pressure, double now, void *ca, void *gfx);
void cv_on_mouse_up(int raw, float mx, float my, void *g, double now, void *ca, void *gfx);
/* canvas/canvas.sats Gesture: argumansiz kurucu = (void *)etiket (bildirim sirasi). */
#define G_PAN ((void *)1)
#define G_PAINT ((void *)2)
#define G_ERASE ((void *)3)
void cv_stroke_tick(int raw, double now, void *ca, void *gfx);
typedef struct {
  int dab_limit; /* ATS bool = int */
} CanvasRejects;
CanvasRejects cv_take_rejects(void *ca);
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
enum { S_OPAQUE = 0, S_RADIUS_LOG = 3, S_HARDNESS = 4, S_DABS_BASIC = 7, S_DABS_ACTUAL = 8, S_DABS_SECOND = 9, S_SLOW_TRACKING = 31,
       S_ELLIPSE_RATIO = 56, S_ELLIPSE_ANGLE = 57,
       S_OFFSET_BY_RANDOM = 18, S_PAINT_MODE = 44, S_PRESSURE_GAIN_LOG = 64 };

static int g_raw;
static void *g_ca;
static void *g_gfx;
static double g_now;

static void render(int w, int h) {
  printf("# render %d %d\n", w, h);
  cv_render(g_raw, w, h, g_ca, g_gfx);
}
/* Senaryo (tus, pan bayragi, ham basinc) olarak yazilir; canvas siniri jest ve UnitF basinc alir (canvas/canvas.sats
 * CanvasGesture). Esleme pencerenin (window/step_pure.dats) yaptigi ve canvas'in eski yonlendirmesiyle (route_down/move/up)
 * ayni: pan bayragi ya da orta tus (2) pan; basma/birakmada 3 silgi, diger boya; harekette 1/3 vurus (kip basmada
 * secilmistir), baska tus yok sayilir (canvas'a gitmez). Basinc: pencerenin girdi durumu gibi sensor degeri > 0 degilse
 * (0, negatif, NaN) fare basinci 0.8 (eski canvas nobetcisi `basinc > 0 degilse 0.8` ile ayni sonuc). Isaret satirlari
 * (`# down ...`) senaryonun ham degerlerini yazar (altin iz degismez). */
static void *gesture_press(int btn, int pan) { return (pan > 0 || btn == 2) ? G_PAN : (btn == 3 ? G_ERASE : G_PAINT); }
static float unit_pressure(float p) { return p > 0.0f ? p : 0.8f; }
static void down(float x, float y, int btn, int pan, float p) {
  printf("# down %a %a %d %d %a %a\n", x, y, btn, pan, p, g_now);
  cv_on_mouse_down(g_raw, x, y, gesture_press(btn, pan), unit_pressure(p), g_now, g_ca, g_gfx);
}
static void move(float x, float y, int btn, int pan, float p) {
  printf("# move %a %a %d %d %a %a\n", x, y, btn, pan, p, g_now);
  if (pan > 0 || btn == 2) cv_on_mouse_move(g_raw, x, y, G_PAN, unit_pressure(p), g_now, g_ca, g_gfx);
  else if (btn == 1 || btn == 3) cv_on_mouse_move(g_raw, x, y, G_PAINT, unit_pressure(p), g_now, g_ca, g_gfx);
}
static void up(float x, float y, int btn, int pan) {
  printf("# up %a %a %d %d\n", x, y, btn, pan);
  cv_on_mouse_up(g_raw, x, y, gesture_press(btn, pan), g_now, g_ca, g_gfx);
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

/* --- Geri al / yinele senaryolari (izin SONUNA eklenir: onceki iz bu izin bayt bayt on ekidir) ---
   Iddialar surucu icinde: glCopyTexSubImage2D gunlugu (gl_record.c) cagri aninda bagli okuma FBO'su ve hedef dokuyla
   tutulur. Havuz kimlikleri izden bellidir: atlas doku/FBO 1..4 (doku n ile FBO n ayni numara), karalama doku/FBO 5,
   tile doku/FBO >= 6. Bir vurusun on-goruntu kopyasi (her yama icin 1 kopya): okuma FBO'su = tile FBO, hedef = atlas
   dokusu (ax, ay), kaynak = tile blogu (px, py). Bir yama takasi (3 kopya, bu sirayla):
     1) tile bloku -> karalama   : fbo = tile FBO, tex = 5, hedef (0,0), kaynak (px,py)
     2) atlas yuvasi -> tile bloku: fbo = atlas FBO, tex = tile dokusu, hedef (px,py), kaynak (ax,ay)
     3) karalama -> atlas yuvasi  : fbo = 5, tex = atlas dokusu, hedef (ax,ay), kaynak (0,0). */
#define SCRATCH_ID 5u
#define HIST_ENTRIES 1000

static void hfail(const char *what, long a, long b) {
  fflush(stdout);
  fprintf(stderr, "FAIL gecmis: %s (%ld, %ld)\n", what, a, b);
  exit(1);
}
#define HCHECK(c, a, b) do { if (!(c)) hfail(#c, (long)(a), (long)(b)); } while (0)

static gl_copy_t g_claims[GL_COPY_LOG_CAP], g_undo_log[GL_COPY_LOG_CAP];

static int is_atlas(unsigned id) { return id >= 1u && id <= 4u; }
static int block_ok(int v, int side) { return v >= 0 && v < side && v % 64 == 0; }

/* Bir vurus: on-goruntu kopyalarini (yama sayisi) dondurur ve g_claims'e yazar; her kopya bicimi denetlenir. */
static long h_stroke(int btn, int n, float x0, float y0, float dx, float dy) {
  long i, k;
  gl_copy_reset();
  stroke(btn, n, x0, y0, dx, dy, 0.016);
  k = gl_copy_n;
  HCHECK(k > 0 && k < GL_COPY_LOG_CAP, k, 0); /* vurus kayda gecer: en az 1 yama */
  for (i = 0; i < k; i++) {
    gl_copy_t c = gl_copy_log[i];
    HCHECK(c.fbo >= 6u && is_atlas(c.tex), c.fbo, c.tex);
    HCHECK(block_ok(c.xo, 4096) && block_ok(c.yo, 4096) && block_ok(c.x, 1024) && block_ok(c.y, 1024), c.xo, c.x);
    HCHECK(c.w == 64 && c.h == 64, c.w, c.h);
    g_claims[i] = c;
  }
  return k;
}

/* undo/redo: kopya sayisini dondurur; GL cagrisi sayisini cagri_n'ye yazar. 3 kopya = 1 yama; gunluk g_undo_log'a. */
static long h_swap(int redo, long *calls) {
  long c0 = gl_record_calls, k, i;
  gl_copy_reset();
  printf("# %s\n", redo ? "redo" : "undo");
  if (redo) cv_redo(g_raw, g_ca, g_gfx); else cv_undo(g_raw, g_ca, g_gfx);
  *calls = gl_record_calls - c0;
  k = gl_copy_n;
  HCHECK(k < GL_COPY_LOG_CAP, k, 0);
  for (i = 0; i < k; i++) g_undo_log[i] = gl_copy_log[i];
  return k;
}

/* Bir takasin (n yama) 3n kopyasi, claims[0..n) yamalariyla (vurus sirasiyla) birebir uyar. Her yama 5 satirlik 3 grup. */
static void h_check_swap(long n) {
  long i;
  for (i = 0; i < n; i++) {
    gl_copy_t c = g_claims[i], a = g_undo_log[3 * i], b = g_undo_log[3 * i + 1], d = g_undo_log[3 * i + 2];
    HCHECK(a.fbo == c.fbo && a.tex == SCRATCH_ID && a.xo == 0 && a.yo == 0 && a.x == c.x && a.y == c.y, i, 1);
    HCHECK((unsigned)b.fbo == c.tex && is_atlas(b.fbo) && b.tex >= 6u && b.xo == c.x && b.yo == c.y && b.x == c.xo &&
           b.y == c.yo, i, 2);
    HCHECK(d.fbo == SCRATCH_ID && d.tex == c.tex && d.xo == c.xo && d.yo == c.yo && d.x == 0 && d.y == 0, i, 3);
    HCHECK(a.w == 64 && a.h == 64 && b.w == 64 && b.h == 64 && d.w == 64 && d.h == 64, i, 4);
  }
}

static gl_copy_t g_saved[GL_COPY_LOG_CAP];

/* undo: vurusun n yamasi 3n kopya (5 GL satiri her kopya); sonra redo ayni 3n kopya, bire bir ayni sirada. */
static void h_undo_redo_pair(long n) {
  long calls, k, i;
  k = h_swap(0, &calls);
  HCHECK(k == 3 * n && calls == 5 * k, k, n);
  h_check_swap(n);
  for (i = 0; i < k; i++) g_saved[i] = g_undo_log[i];
  k = h_swap(1, &calls);
  HCHECK(k == 3 * n && calls == 5 * k, k, n);
  for (i = 0; i < k; i++) {
    gl_copy_t u = g_saved[i], r = g_undo_log[i];
    HCHECK(u.fbo == r.fbo && u.tex == r.tex && u.xo == r.xo && u.yo == r.yo && u.x == r.x && u.y == r.y, i, 0);
  }
  h_check_swap(n);
}

static long h_none(int redo) {
  long calls, k = h_swap(redo, &calls);
  HCHECK(k == 0 && calls == 0, k, calls); /* sinirda ne GL cagrisi ne kopya */
  return k;
}

static void history_scenarios(void) {
  long n_a, n_b, n_c, n_e, drained = 0, calls, k, i;
  static long sc[1010];
  long N = 1005, sum = 0, undone = 0;

  printf("# history\n");
  cv_apply_startup(g_raw, g_ca);
  /* kucuk firca, seyrek dab (fill_layer ile ayni ayarlar): vurus basina birkac dab, birkac yama; iz boyutu makul kalir */
  setting(S_RADIUS_LOG, 2.5f);
  setting(S_DABS_ACTUAL, 0.2f);
  setting(7, 0.0f);
  setting(9, 0.0f);

  /* (d) onceki senaryodan kalan gecmisi bosalt: geri alinabilir kayit sayisi <= HIST_ENTRIES; bos sinirda islem yok. */
  printf("# history drain\n");
  for (;;) {
    k = h_swap(0, &calls);
    if (k == 0) { HCHECK(calls == 0, calls, 0); break; }
    HCHECK(k % 3 == 0 && calls == 5 * k, k, calls);
    drained++;
    HCHECK(drained <= HIST_ENTRIES, drained, 0);
  }
  printf("# drained %ld\n", drained);
  h_none(0); /* tabanda geri al: islem yok */
  h_none(0);

  /* (a) vurus, geri al, ileri al; yeni vurus ileri dali keser (kalan yinele artik yok) */
  printf("# history a\n");
  n_a = h_stroke(1, 3, 100.0f, 100.0f, 3.0f, 0.0f);
  h_undo_redo_pair(n_a);
  h_none(1);          /* tepede yinele: islem yok */
  h_none(1);

  /* (b) iki vurus, iki geri al, yeni vurus: yinele dali kesildi */
  printf("# history b\n");
  n_b = h_stroke(1, 3, 130.0f, 100.0f, 3.0f, 1.0f);
  {
    long nb2 = h_stroke(1, 3, 160.0f, 110.0f, 3.0f, 1.0f);
    k = h_swap(0, &calls); /* en son vurus (B2) */
    HCHECK(k == 3 * nb2 && calls == 5 * k, k, nb2);
    h_check_swap(nb2);
    k = h_swap(0, &calls); /* B1 */
    HCHECK(k == 3 * n_b && calls == 5 * k, k, n_b);
  }
  n_c = h_stroke(1, 3, 115.0f, 105.0f, 3.0f, 0.0f); /* gecmis: [a, C]; B1/B2 artik yok */
  h_none(1);                                         /* dal kesildi: ileri alinacak bir sey yok */
  k = h_swap(0, &calls);
  HCHECK(k == 3 * n_c && calls == 5 * k, k, n_c);
  h_check_swap(n_c);
  k = h_swap(0, &calls);                             /* a vurusu hala var */
  HCHECK(k == 3 * n_a && calls == 5 * k, k, n_a);
  h_none(0);                                         /* sinir: bos */
  k = h_swap(1, &calls);
  HCHECK(k == 3 * n_a && calls == 5 * k, k, n_a);
  k = h_swap(1, &calls);
  HCHECK(k == 3 * n_c && calls == 5 * k, k, n_c);
  h_none(1);                                         /* B1/B2 yineleme icinde yok */

  /* (c) silgi vurusu ve geri al */
  printf("# history c\n");
  n_e = h_stroke(3, 3, 100.0f, 100.0f, 3.0f, 0.0f);
  h_undo_redo_pair(n_e);

  /* (e) halka sarmasi: N > 1000 kucuk vurus; en cok 1000 kayit geri alinir, 1001. geri al islemsiz */
  printf("# history e\n");
  for (i = 0; i < N; i++) {
    sc[i] = h_stroke(1, 3, 100.0f + 3.0f * (float)(i % 10), 100.0f + 3.0f * (float)(i % 7), 3.0f, 0.0f);
    HCHECK(sc[i] <= 64, sc[i], i);
  }
  for (i = N - HIST_ENTRIES; i < N; i++) sum += sc[i];
  HCHECK(sum < 16384, sum, 0); /* yama havuzu dolmaz: kayit sinirini yalniz halka belirler */
  for (;;) {
    long k0 = h_swap(0, &calls);
    if (k0 == 0) { HCHECK(calls == 0, calls, 0); break; }
    HCHECK(k0 == 3 * sc[N - 1 - undone], k0, undone); /* en yeni vurus once */
    undone++;
    HCHECK(undone <= HIST_ENTRIES, undone, 0);
  }
  HCHECK(undone == HIST_ENTRIES, undone, 0);
  h_none(0); /* 1001. geri al: islem yok */
  for (i = 0; i < HIST_ENTRIES; i++) {
    k = h_swap(1, &calls);
    HCHECK(k == 3 * sc[N - HIST_ENTRIES + i], k, i); /* en eskiden en yeniye */
  }
  h_none(1);
  render(800, 600);
}

/* --- Bekleme tiki ve birakma yetismesi (izin SONUNA eklenir: onceki iz davranis degisikligi disinda bu izin on ekidir;
   `# tick` isaretleri). Iddialar surucu icinde: dab sayisi = glTranslatef sayisi (gl_record_translates). ---
   Senaryo: hizli yarim daire (12 hareket, 4 ms arayla, yaricap 150), duraklama (cv_stroke_tick, 10 ms arayla), devam, birakma.
   SMOOTH 3 (boya), SMOOTH 0 kontrolu (boya) ve silgi (SMOOTH 3). Tik, yalniz vurus tutulurken (pencere bos degilken) etkilidir. */
static int g_tick_fail;
#define TCHECK(c, a) do { if (!(c)) { g_tick_fail++; printf("# tick FAIL %s (%ld)\n", #c, (long)(a)); \
                                       fprintf(stderr, "tick FAIL %s (%ld)\n", #c, (long)(a)); } } while (0)

static long tick_dabs(double dt) {
  long t0 = gl_record_translates;
  g_now += dt;
  printf("# tick %a\n", g_now);
  cv_stroke_tick(g_raw, g_now, g_ca, g_gfx);
  return gl_record_translates - t0;
}

static long move_dabs(float x, float y, int btn, double dt) {
  long t0 = gl_record_translates;
  g_now += dt;
  move(x, y, btn, 0, 0.6f);
  return gl_record_translates - t0;
}

#define TK_N 40
/* Bir vurus: yarim daire, TK_N tik, devam, TK_N tik daha (g_tk2), birakma. tk[i] = i. tikin dab sayisi; *rel = birakmanin
   dab sayisi. Iki duraklama da yetistirdigi icin mesafe dab'i yoktur; birakma GERCEK adimdir (E9, StepReal): son tikten
   4 ms sonra, dab/saniye 40 ile 0.16 zaman dab'i + onceki adimlarin kesirli dab artigi = 1 (uc senaryoda da). (Eskiden 0: sentetik
   tikte 0 yapilan dab/saniye ayarinin kopyasi geri yuklemeden sonraki ilk gercek adimda hala 0'di; E9 hatasi.) */
static long g_tk2[TK_N];
static void tick_stroke(int btn, float smooth, long *tk, long *before, long *after, long *rel) {
  long *tk2 = g_tk2;
  int i;
  long t0;
  CanvasRejects rj;
  const float cx = 400.0f, cy = 300.0f, r = 150.0f;
  setting(S_SLOW_TRACKING, smooth);
  g_now += 0.5;
  t0 = gl_record_translates;
  down(cx + r, cy, btn, 0, 0.6f);
  for (i = 1; i <= 12; i++) {
    float a = 3.14159265f * (float)i / 12.0f;
    move_dabs(cx + r * cosf(a), cy + r * sinf(a), btn, 0.004);
  }
  *before = gl_record_translates - t0;
  for (i = 0; i < TK_N; i++) tk[i] = tick_dabs(0.010);
  t0 = gl_record_translates;
  for (i = 1; i <= 6; i++) move_dabs(cx - r - 12.0f * (float)i, cy + 20.0f * (float)i, btn, 0.004);
  *after = gl_record_translates - t0;
  for (i = 0; i < TK_N; i++) tk2[i] = tick_dabs(0.010);
  t0 = gl_record_translates;
  g_now += 0.004;
  up(cx - r - 72.0f, cy + 120.0f, btn, 0);
  *rel = gl_record_translates - t0;
  printf("# tick per-tick dabs, pause 1:");
  for (i = 0; i < TK_N; i++) printf(" %ld", tk[i]);
  printf("\n# tick per-tick dabs, pause 2:");
  for (i = 0; i < TK_N; i++) printf(" %ld", tk2[i]);
  printf("\n");
  rj = cv_take_rejects(g_ca);
  TCHECK(rj.dab_limit == 0, rj.dab_limit);
}

static long sum_range(const long *a, int lo, int hi) {
  long s = 0;
  int i;
  for (i = lo; i < hi; i++) s += a[i];
  return s;
}

static void tick_scenarios(void) {
  long tk[TK_N], before, after, rel, extra;
  int i;
  printf("# tick\n");
  cv_apply_startup(g_raw, g_ca);
  for (i = 0; i < 28; i++) wheel(400, 300, -1); /* katman dolu senaryosundan sonra yakinlastirma 1'e doner */
  setting(S_RADIUS_LOG, 2.0f);
  setting(S_HARDNESS, 0.8f);
  setting(S_DABS_ACTUAL, 2.0f);
  /* dab/saniye varsayilan (40) kalir: tikler ve yetisme zamana bagli dab basmaz (StepSynthetic, stroke_queue_push), yalniz hareket basar */
  render(800, 600);

  printf("# tick smooth3 paint\n");
  tick_stroke(1, 3.0f, tk, &before, &after, &rel);
  printf("# tick smooth3 paint: before=%ld first_ticks=%ld,%ld,%ld ticks_total=%ld last10=%ld after=%ld ticks2_total=%ld rel=%ld\n", before,
         tk[0], tk[1], tk[2], sum_range(tk, 0, TK_N), sum_range(tk, TK_N - 10, TK_N), after, sum_range(g_tk2, 0, TK_N), rel);
  TCHECK(before > 0, before);
  TCHECK(sum_range(tk, 0, TK_N) > 0, sum_range(tk, 0, TK_N));  /* duraklamada cizgi imlece yaklasir */
  TCHECK(tk[0] > 0, tk[0]);
  TCHECK(sum_range(tk, TK_N - 10, TK_N) == 0, sum_range(tk, TK_N - 10, TK_N)); /* yetisti: son 10 tik dab cizmez */
  TCHECK(rel == 1, rel); /* yetismis firca: mesafe dab'i yok; gercek 4 ms zaman dab'i + artik = 1 (E9 gerileme: eskiden 0) */

  printf("# tick smooth0 paint\n");
  tick_stroke(1, 0.0f, tk, &before, &after, &rel);
  printf("# tick smooth0 paint: before=%ld first_ticks=%ld,%ld,%ld ticks_total=%ld last10=%ld after=%ld ticks2_total=%ld rel=%ld\n", before,
         tk[0], tk[1], tk[2], sum_range(tk, 0, TK_N), sum_range(tk, TK_N - 10, TK_N), after, sum_range(g_tk2, 0, TK_N), rel);
  TCHECK(before > 0, before);
  TCHECK(sum_range(tk, 3, TK_N) == 0, sum_range(tk, 3, TK_N)); /* yalniz spline penceresinin tutulu noktalari bosalir */
  TCHECK(rel == 1, rel);

  printf("# tick smooth3 erase\n");
  tick_stroke(3, 3.0f, tk, &before, &after, &rel);
  printf("# tick smooth3 erase: before=%ld first_ticks=%ld,%ld,%ld ticks_total=%ld last10=%ld after=%ld ticks2_total=%ld rel=%ld\n", before,
         tk[0], tk[1], tk[2], sum_range(tk, 0, TK_N), sum_range(tk, TK_N - 10, TK_N), after, sum_range(g_tk2, 0, TK_N), rel);
  TCHECK(sum_range(tk, 0, TK_N) > 0, sum_range(tk, 0, TK_N));
  TCHECK(sum_range(tk, TK_N - 10, TK_N) == 0, sum_range(tk, TK_N - 10, TK_N));
  TCHECK(rel == 1, rel);

  /* Bekleme yok: hizli vurus hemen birakilir; SMOOTH 3'te firca geride kalir, birakma yetismesi dab ekler. */
  printf("# tick release settle\n");
  setting(S_SLOW_TRACKING, 3.0f);
  g_now += 0.5;
  down(100.0f, 500.0f, 1, 0, 0.6f);
  for (i = 1; i <= 8; i++) move_dabs(100.0f + 40.0f * (float)i, 500.0f + 10.0f * sinf((float)i), 1, 0.004);
  extra = gl_record_translates;
  g_now += 0.004;
  up(420.0f, 500.0f, 1, 0);
  extra = gl_record_translates - extra;
  printf("# tick release settle: up=%ld\n", extra);
  TCHECK(extra > 0, extra);

  /* Vurus yokken ve pan'da tik islemsizdir (GL cagrisi yok). */
  printf("# tick idle\n");
  extra = 0;
  for (i = 0; i < 3; i++) extra += tick_dabs(0.010);
  down(300.0f, 300.0f, 1, 1, 0.0f);
  for (i = 0; i < 3; i++) extra += tick_dabs(0.010);
  up(300.0f, 300.0f, 1, 1);
  TCHECK(extra == 0, extra);
  render(800, 600);
}

/* --- Karo dikisi (izin SONUNA eklenir) ---
   Kullanici bildirimi (2026-12-15): yari saydam firca (kaerhon 17 Airbrush_a, opaque 0.5) ile karo sinirinda tam boy
   1 piksellik dikis. Neden ekrana bileskede: karo dortgenleri 0.5 / zoom tasiriliyordu, komsu dortgenler ortak kenarda 1
   ekran pikseli ortusuyor ve o serit iki kez karistiriliyordu (veri dokuda sureklidir). Iddia: cizilen her karo
   dortgeni tam karo dikdortgenidir ([k*1024, k*1024 + 1024], doku [0, 1]) ve hicbir iki dortgen pozitif alanla
   ortusmez; komsu dortgenler ortak kenari paylasir (en az bir komsu cift: iddia bos degil). */
static int g_seam_fail;
#define SCHECK(c, a) do { if (!(c)) { g_seam_fail++; printf("# seam FAIL %s (%ld)\n", #c, (long)(a)); \
                                       fprintf(stderr, "seam FAIL %s (%ld)\n", #c, (long)(a)); } } while (0)

static int seam_rect_ok(const gl_quad_t *q) {
  float x0 = q->x[0], y0 = q->y[0], x1 = q->x[1], y1 = q->y[2];
  return q->x[2] == x1 && q->x[3] == x0 && q->y[1] == y0 && q->y[3] == y1 &&
         x1 - x0 == 1024.0f && y1 - y0 == 1024.0f && fmodf(x0, 1024.0f) == 0.0f && fmodf(y0, 1024.0f) == 0.0f &&
         q->s[0] == 0.0f && q->t[0] == 1.0f && q->s[1] == 1.0f && q->t[1] == 1.0f &&
         q->s[2] == 1.0f && q->t[2] == 0.0f && q->s[3] == 0.0f && q->t[3] == 0.0f;
}

static void seam_render(const char *what, int w, int h) {
  long n, i, j, bad = 0, overlap = 0, adjacent = 0, blend_bad = 0;
  gl_quad_reset();
  render(w, h);
  n = gl_quad_n;
  SCHECK(n <= GL_QUAD_LOG_CAP, n);
  if (n > GL_QUAD_LOG_CAP) n = GL_QUAD_LOG_CAP;
  for (i = 0; i < n; i++) {
    const gl_quad_t *a = &gl_quad_log[i];
    if (!seam_rect_ok(a)) bad++;
    /* Karo dokusu on-carpilmis renk tutar (dab: GL_ONE, 1 - src_a): ekrana da GL_ONE, 1 - src_a ile biner. */
    if (!(a->blend_on && a->blend_s == GL_ONE && a->blend_d == GL_ONE_MINUS_SRC_ALPHA)) blend_bad++;
    for (j = i + 1; j < n; j++) {
      const gl_quad_t *b = &gl_quad_log[j];
      float ox = fminf(a->x[1], b->x[1]) - fmaxf(a->x[0], b->x[0]);
      float oy = fminf(a->y[2], b->y[2]) - fmaxf(a->y[0], b->y[0]);
      if (ox > 0.0f && oy > 0.0f) overlap++;
      if ((ox == 0.0f && oy > 0.0f) || (oy == 0.0f && ox > 0.0f)) adjacent++;
    }
  }
  printf("# seam %s: quads=%ld adjacent=%ld overlap=%ld bad_rect=%ld\n", what, n, adjacent, overlap, bad);
  SCHECK(n > 1, n);
  SCHECK(adjacent > 0, adjacent);
  SCHECK(overlap == 0, overlap);
  SCHECK(bad == 0, bad);
  SCHECK(blend_bad == 0, blend_bad);
}

static void seam_scenarios(void) {
  int i;
  printf("# seam\n");
  /* kullanicinin oturumu: group 7 brush 17, size 4.7, opaque 0.5, sharp 0.36, grain 0, pigment 1, smooth 0,
     pressure 0, twist 1, renk 0.729 */
  printf("# catalog 7 17\n");
  cv_apply_catalog_brush(g_raw, (void *)(intptr_t)7, 17, g_ca);
  setting(S_RADIUS_LOG, 4.7f);
  setting(S_OPAQUE, 0.5f);
  setting(S_HARDNESS, 0.36f);
  setting(S_OFFSET_BY_RANDOM, 0.0f);
  setting(S_PAINT_MODE, 1.0f);
  setting(S_SLOW_TRACKING, 0.0f);
  setting(S_PRESSURE_GAIN_LOG, 0.0f);
  setting(S_ELLIPSE_RATIO, 1.0f);
  cv_set_brush_color(g_raw, 0.729f, 0.729f, 0.729f, g_ca);
  stroke(1, 12, 100.0f, 300.0f, 50.0f, 1.5f, 0.008);
  seam_render("zoom_a", 800, 600);
  for (i = 0; i < 5; i++) wheel(410, 290, 1);
  seam_render("zoom_b", 800, 600);
  for (i = 0; i < 6; i++) wheel(397, 311, 1);
  seam_render("zoom_c", 1280, 800);
  for (i = 0; i < 30; i++) wheel(400, 300, 1); /* alt kirpma 0.02: katmanin tum karolari */
  seam_render("zoom_min", 1400, 1400);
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
  g_gfx = gfx_new();
  c = canvas_create(brush, g_ca);
  g_raw = c;
  gfx_init(g_gfx); /* geri al GPU havuzu (acilista bir kez): 5 doku + 5 FBO */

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
  history_scenarios();
  tick_scenarios();
  seam_scenarios();

  canvas_arena_free(g_ca);
  gfx_free(g_gfx);
  fflush(stdout);
  fprintf(stderr, "canvas_trace gl_calls=%ld\n", gl_record_calls);
  return (g_tick_fail || g_seam_fail) ? 1 : 0;
}
