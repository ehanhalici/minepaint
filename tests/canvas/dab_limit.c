/* tests/canvas/dab_limit.c
 * Hareket basina dab tavani (canvas/dab_driver.sats MAX_DABS_PER_MOTION = 65536) spesifikasyon testi; tests/canvas/run.sh
 * derler ve kosar (GERCEK canvas + motor birimleri, kaydedici GL; GL ciktisi susturulur, yalniz sayilir).
 *
 * Senaryo: asiri yogun firca (dabs_per_actual_radius = 1e6, kucuk yaricap) ile tek alt adimli bir segment, motordan
 * milyonlarca dab ister. Beklenen:
 *   1. o hareket TAM MAX_DABS_PER_MOTION dab cizer (tek tile: dab basina bir glTranslatef) ve surec durmaz;
 *   2. ret verisi (cv_take_rejects().dab_limit) bir kez true, sonraki okumada false;
 *   3. firca yeniden baslatmaya isaretlidir: sonraki ornek dab cizmez (vurus oraya yeniden oturur);
 *   4. ondan sonraki ornek normal boyar (dab > 0, hepsi sonlu) ve yeni bir vurus da normal boyar, ret yok;
 *   5. sinirsiz dab (anti-alias paydasi 1 - sertlik binary32'de 0: yaricap 1000, sertlik 1, anti_aliasing 1e-5;
 *      libmypaint'te +inf yaricap) hicbir sey cizmez ve ret verisi uretmez; ayarlar normale donunce ayni vurusun
 *      sonraki dab'lari normal boyar;
 *   6. arenalar birakilinca canli blok 0.
 * (Canvas havuzu dolulugu artik calisma zamani reti degildir: canvas_create'in on kosulu n < CANVAS_CAP statiktir,
 *  dolu havuzda cagri derlenmez: tests/negative/canvas_create_pool_full.dats.)
 * Her iddia `ok   ...` ya da `FAIL ...` satiri yazar; cikis kodu FAIL varsa 1.
 */
#include <math.h>
#include <stdio.h>

#include "gl_record.h"

void *brush_arena_new(void);
/* minepaint_brush_new: BrushId(n) = int; arena kapasitesi ATS tarafinda statik on kosuldur (bos arenada 0 < BRUSH_CAP). */
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void *canvas_arena_new(void *ba);
void canvas_arena_free(void *ca);
/* cizim ara katmani (gfx/gfx.sats; GFX_IO kaniti silinir) */
void *gfx_new(void);
void gfx_free(void *g);
/* canvas_create: CanvasId(n) = int; havuz kapasitesi ve firca tutamaci ATS tarafinda statik on kosuldur. */
int canvas_create(int brush, void *ca);
void cv_render(int raw, int w, int h, void *ca, void *gfx);
void cv_on_mouse_down(int raw, float mx, float my, void *g, float pressure, double now, void *ca, void *gfx);
void cv_on_mouse_move(int raw, float mx, float my, void *g, float pressure, double now, void *ca, void *gfx);
void cv_on_mouse_up(int raw, float mx, float my, void *g, double now, void *ca, void *gfx);
/* canvas/canvas.sats Gesture: argumansiz kurucu = (void *)etiket (bildirim sirasi). */
#define G_PAN ((void *)1)
#define G_PAINT ((void *)2)
#define G_ERASE ((void *)3)
void cv_set_brush_setting(int raw, int id, float v, void *ca);
void cv_stroke_tick(int raw, double now, void *ca, void *gfx);
float cv_get_brush_setting(int raw, int id, void *ca);
typedef struct {
  float x, y;
} Smoothed;
Smoothed minepaint_brush_smoothed(int b, void *ba); /* salt okuma: motorun yumusatilmis konumu (StX, StY) */
typedef struct {
  int dab_limit; /* ATS bool = int */
} CanvasRejects;
CanvasRejects cv_take_rejects(void *ca);

#define DL(n) void n(void);
#include "canvas_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "canvas_dl.h"
#undef DL

#define MAX_DABS_PER_MOTION 65536L
enum { S_RADIUS_LOG = 3, S_HARDNESS = 4, S_ANTI_ALIASING = 6, S_DABS_BASIC = 7, S_DABS_ACTUAL = 8, S_DABS_SECOND = 9,
       S_SLOW_TRACKING = 31 };

static void *g_gfx;
static int g_total, g_fail;
static void check(int cond, const char *what, long got) {
  g_total++;
  if (!cond) g_fail++;
  printf("%s dab_limit: %s (%ld)\n", cond ? "ok  " : "FAIL", what, got);
}

static int g_raw, g_brush;
static void *g_ca, *g_ba;
static double g_now = 50.0;

static long moved(float x, float y) {
  long t0 = gl_record_translates;
  g_now += 0.005;
  cv_on_mouse_move(g_raw, x, y, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  return gl_record_translates - t0;
}

/* Bekleme tiki ve birakma yetismesi: tik dab tavanina ve ret verisine normal yoldan tabidir; yetisme SETTLE_MAX_STEPS (32)
 * adimla sinirlidir, tavana takilmaz; yetistikten sonra firca birakma noktasinin 0.5 dunya pikseli icindedir (kamera 0,
 * yakinlastirma 1: dunya = ekran konumu). */
static long tick_dabs(double dt) {
  long t0 = gl_record_translates;
  g_now += dt;
  cv_stroke_tick(g_raw, g_now, g_ca, g_gfx);
  return gl_record_translates - t0;
}

static double dist_to(float x, float y) {
  Smoothed s = minepaint_brush_smoothed(g_brush, g_ba);
  return sqrt((double)(s.x - x) * (double)(s.x - x) + (double)(s.y - y) * (double)(s.y - y));
}

/* Hizli dogru vurus (8 hareket, 4 ms) ve hemen birakma: doner birakmanin dab sayisi; *gap = birakma oncesi firca-imlec uzakligi. */
static long fast_release(float smooth, double *gap, double *after) {
  long t0, d;
  int i;
  cv_set_brush_setting(g_raw, S_SLOW_TRACKING, smooth, g_ca);
  g_now += 0.5;
  cv_on_mouse_down(g_raw, 100.0f, 400.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  for (i = 1; i <= 8; i++) {
    g_now += 0.004;
    cv_on_mouse_move(g_raw, 100.0f + 40.0f * (float)i, 400.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  }
  *gap = dist_to(420.0f, 400.0f);
  t0 = gl_record_translates;
  g_now += 0.004;
  cv_on_mouse_up(g_raw, 420.0f, 400.0f, G_PAINT, g_now, g_ca, g_gfx);
  d = gl_record_translates - t0;
  *after = dist_to(420.0f, 400.0f);
  return d;
}

static void tick_checks(void) {
  long d, d0, sum, sum_last;
  double gap, after, gap0, after0;
  int i;
  CanvasRejects rj;
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, 2.0f, g_ca);
  cv_set_brush_setting(g_raw, S_HARDNESS, 0.8f, g_ca);
  cv_set_brush_setting(g_raw, S_ANTI_ALIASING, 1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_ACTUAL, 2.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_BASIC, 0.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_SECOND, 0.0f, g_ca);
  (void)cv_take_rejects(g_ca);

  /* birakma yetismesi */
  d0 = fast_release(0.0f, &gap0, &after0);
  d = fast_release(3.0f, &gap, &after);
  check(after0 <= 0.5, "SMOOTH 0: spline penceresi bosalinca firca birakma noktasinda (yetisme adimi gerekmez)", (long)(after0 * 1000.0));
  check(gap > 0.5 && gap > gap0, "SMOOTH 3: hizli vurusta firca imlecin gerisinde (SMOOTH 0'dan fazla)", (long)gap);
  check(after <= 0.5, "SMOOTH 3: birakmadan sonra firca birakma noktasinin 0.5 px icinde", (long)(after * 1000.0));
  check(d > d0 && d < MAX_DABS_PER_MOTION, "SMOOTH 3: yetisme dab ekler, tavanin altinda", d - d0);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "yetisme dab_limit retine takilmaz", rj.dab_limit);
  /* cok uzak hedef + cok agir yumusatma: 32 adimda yetisemeyebilir, yine sonlu ve sinirli */
  d = fast_release(100.0f, &gap, &after);
  check(d < MAX_DABS_PER_MOTION && gl_record_bad_translates == 0, "agir yumusatmada yetisme sinirli ve sonlu", d);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "agir yumusatmada ret yok", rj.dab_limit);
  cv_set_brush_setting(g_raw, S_SLOW_TRACKING, 0.0f, g_ca);

  /* tik: vurus yokken islemsiz */
  d = tick_dabs(0.01);
  check(d == 0, "vurus yokken tik dab cizmez", d);
  /* tik: SMOOTH 3'te firca imlece yaklasir, yetisince dab cizmez (dab/saniye 40: tik zamana bagli dab basmaz) */
  cv_set_brush_setting(g_raw, S_DABS_SECOND, 40.0f, g_ca);
  cv_set_brush_setting(g_raw, S_SLOW_TRACKING, 3.0f, g_ca);
  g_now += 0.5;
  cv_on_mouse_down(g_raw, 100.0f, 500.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  for (i = 1; i <= 8; i++) {
    g_now += 0.004;
    cv_on_mouse_move(g_raw, 100.0f + 40.0f * (float)i, 500.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  }
  sum = 0;
  sum_last = 0;
  for (i = 0; i < 40; i++) {
    d = tick_dabs(0.01);
    sum += d;
    if (i >= 30) sum_last += d;
  }
  check(sum > 0, "SMOOTH 3: bekleme tikleri dab cizer (firca imlece yaklasir)", sum);
  check(sum_last == 0, "SMOOTH 3: yetisince tikler dab cizmez", sum_last);
  check(dist_to(420.0f, 500.0f) <= 0.5, "SMOOTH 3: tiklerden sonra firca imlecin 0.5 px icinde", (long)(dist_to(420.0f, 500.0f) * 1000.0));
  d = tick_dabs(2.0); /* uzun ara tek tikte: segment tavani 100 adim, sonlu ve sinirli */
  check(d >= 0 && d < MAX_DABS_PER_MOTION && gl_record_bad_translates == 0, "uzun aralikli tik sonlu ve sinirli", d);
  cv_on_mouse_up(g_raw, 420.0f, 500.0f, G_PAINT, g_now, g_ca, g_gfx);
  check(cv_get_brush_setting(g_raw, S_DABS_SECOND, g_ca) == 40.0f, "tik ve yetisme dab/saniye degerini geri yazar", (long)cv_get_brush_setting(g_raw, S_DABS_SECOND, g_ca));
  cv_set_brush_setting(g_raw, S_DABS_SECOND, 0.0f, g_ca);
  /* tik: pan'da islemsiz */
  cv_on_mouse_down(g_raw, 300.0f, 300.0f, G_PAN, 0.0f, g_now, g_ca, g_gfx);
  d = tick_dabs(0.01);
  check(d == 0, "pan'da tik dab cizmez", d);
  cv_on_mouse_up(g_raw, 300.0f, 300.0f, G_PAN, g_now, g_ca, g_gfx);
  cv_set_brush_setting(g_raw, S_SLOW_TRACKING, 0.0f, g_ca);

  /* tik: dab tavani normal yoldan: yogun firca, ilk segment tikle hazir olur ve tavanda kesilir */
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, -1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_ACTUAL, 1e6f, g_ca);
  g_now += 0.5;
  cv_on_mouse_down(g_raw, 600.0f, 100.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  g_now += 0.005;
  cv_on_mouse_move(g_raw, 600.5f, 100.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  g_now += 0.005;
  cv_on_mouse_move(g_raw, 601.0f, 100.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  d = tick_dabs(0.005);
  check(d == MAX_DABS_PER_MOTION, "tik tavanda kesilir (tam MAX_DABS_PER_MOTION dab)", d);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit != 0, "tik dab_limit ret verisi uretir", rj.dab_limit);
  cv_on_mouse_up(g_raw, 601.0f, 100.0f, G_PAINT, g_now, g_ca, g_gfx);
  (void)cv_take_rejects(g_ca);
  check(gl_record_bad_translates == 0, "tik ve yetisme sonrasi tum otelemeler sonlu", gl_record_bad_translates);
}

int main(void) {
  void *ba;
  int b, brush, c, i;
  long d, normal;
  CanvasRejects rj;
#define DL(n) n();
#include "canvas_dl.h"
#undef DL
  gl_record_mute = 1;
  ba = brush_arena_new();
  b = minepaint_brush_new(ba);
  minepaint_brush_apply_startup(b, ba);
  brush = b; /* tutamac tipte yasayan firca: stash/claim yok */
  g_ca = canvas_arena_new(ba);
  g_gfx = gfx_new();
  c = canvas_create(brush, g_ca);
  g_raw = c;
  g_brush = brush;
  g_ba = ba;
  cv_render(g_raw, 800, 600, g_ca, g_gfx); /* katman */

  /* yogun firca: kucuk yaricap, yaricap basina 1e6 dab */
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, -1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_BASIC, 0.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_SECOND, 0.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_ACTUAL, 1e6f, g_ca);
  cv_on_mouse_down(g_raw, 100.0f, 100.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  d = moved(100.5f, 100.0f);
  check(d == 0, "pencere dolmadan dab yok (1)", d);
  d = moved(101.0f, 100.0f);
  check(d == 0, "pencere dolmadan dab yok (2)", d);
  d = moved(101.5f, 100.0f); /* ilk segment: tek alt adim, milyonlarca dab istenir */
  check(d == MAX_DABS_PER_MOTION, "kesilen hareket tam MAX_DABS_PER_MOTION dab cizdi", d);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit != 0, "ret verisi dab_limit = true", rj.dab_limit);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "ret bir kez raporlanir (ikinci okuma false)", rj.dab_limit);

  /* normal yogunluk; firca yeniden baslatmaya isaretli: sonraki ornek dab cizmez, ondan sonraki boyar */
  cv_set_brush_setting(g_raw, S_DABS_ACTUAL, 2.0f, g_ca);
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, 2.0f, g_ca);
  d = moved(102.0f, 100.0f);
  check(d == 0, "kesilmeden sonraki ornek yeniden baslatir (dab yok)", d);
  normal = 0;
  for (i = 1; i <= 20; i++) normal += moved(102.0f + 6.0f * (float)i, 100.0f + 2.0f * (float)i);
  check(normal > 0 && normal < MAX_DABS_PER_MOTION, "sonraki ornekler normal boyar", normal);
  cv_on_mouse_up(g_raw, 220.0f, 140.0f, G_PAINT, g_now, g_ca, g_gfx);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "normal boyamada ret yok", rj.dab_limit);

  /* yeni vurus */
  g_now += 0.1;
  cv_on_mouse_down(g_raw, 300.0f, 300.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  normal = 0;
  for (i = 1; i <= 20; i++) normal += moved(300.0f + 5.0f * (float)i, 300.0f - 3.0f * (float)i);
  cv_on_mouse_up(g_raw, 400.0f, 240.0f, G_PAINT, g_now, g_ca, g_gfx);
  check(normal > 0 && normal < MAX_DABS_PER_MOTION, "yeni vurus normal boyar", normal);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "yeni vurusta ret yok", rj.dab_limit);
  check(gl_record_bad_translates == 0, "tum dab otelemeleri sonlu", gl_record_bad_translates);

  /* sinirsiz dab: yaricap 1000 (kirpilmis), sertlik 1, anti_aliasing 1e-5 -> 1 - final_h = 0 (eski +inf yaricap) */
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, 9.0f, g_ca);
  cv_set_brush_setting(g_raw, S_HARDNESS, 1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_ANTI_ALIASING, 1e-5f, g_ca);
  g_now += 0.1;
  cv_on_mouse_down(g_raw, 500.0f, 500.0f, G_PAINT, 0.5f, g_now, g_ca, g_gfx);
  normal = 0;
  for (i = 1; i <= 20; i++) normal += moved(500.0f + 5.0f * (float)i, 500.0f + 3.0f * (float)i);
  check(normal == 0, "sinirsiz dab (anti-alias paydasi 0) hicbir sey cizmez", normal);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "sinirsiz dab tavan reddi uretmez", rj.dab_limit);
  /* ayni vurus, anti_aliasing 1 ve kucuk yaricap: sonraki dab'lar normal boyar */
  cv_set_brush_setting(g_raw, S_ANTI_ALIASING, 1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, 2.0f, g_ca);
  normal = 0;
  for (i = 21; i <= 40; i++) normal += moved(500.0f + 5.0f * (float)i, 500.0f + 3.0f * (float)i);
  cv_on_mouse_up(g_raw, 700.0f, 620.0f, G_PAINT, g_now, g_ca, g_gfx);
  check(normal > 0 && normal < MAX_DABS_PER_MOTION, "sinirsiz dab'dan sonra ayni vurus normal boyar", normal);
  check(gl_record_bad_translates == 0, "sinirsiz dab sonrasi tum otelemeler sonlu", gl_record_bad_translates);

  tick_checks();

  canvas_arena_free(g_ca);
  gfx_free(g_gfx);
  printf("dab_limit: %d iddia, %d FAIL\n", g_total, g_fail);
  return g_fail ? 1 : 0;
}
