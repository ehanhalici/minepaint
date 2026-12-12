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
/* canvas_create: CanvasId(n) = int; havuz kapasitesi ve firca tutamaci ATS tarafinda statik on kosuldur. */
int canvas_create(int brush, void *ca);
void cv_render(int raw, int w, int h, void *ca);
void cv_on_mouse_down(int raw, float mx, float my, int btn, int is_pan, float pressure, double now, void *ca);
void cv_on_mouse_move(int raw, float mx, float my, int btn, int is_pan, float pressure, double now, void *ca);
void cv_on_mouse_up(int raw, float mx, float my, int btn, int is_pan, double now, void *ca);
void cv_set_brush_setting(int raw, int id, float v, void *ca);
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

static int g_total, g_fail;
static void check(int cond, const char *what, long got) {
  g_total++;
  if (!cond) g_fail++;
  printf("%s dab_limit: %s (%ld)\n", cond ? "ok  " : "FAIL", what, got);
}

static int g_raw;
static void *g_ca;
static double g_now = 50.0;

static long moved(float x, float y) {
  long t0 = gl_record_translates;
  g_now += 0.005;
  cv_on_mouse_move(g_raw, x, y, 1, 0, 0.5f, g_now, g_ca);
  return gl_record_translates - t0;
}

static long render_calls(void) {
  long c0 = gl_record_calls;
  cv_render(g_raw, 800, 600, g_ca);
  return gl_record_calls - c0;
}

/* Hizli, hafif kivrimli bir vurus (btn 1 = boya, 3 = silgi: silgide onizleme ve yetisme yoktur). Doner: toplam dab;
 * *up = yalniz birakma olayinin cizdigi dab (vurus sonu segmenti + yumusatma yetismesi); *mid / *post = vurus ortasinda
 * (son harekette) ve birakmadan sonra bir karenin GL cagri sayisi (aradaki fark: ham cizgi onizlemesi). */
static long smooth_stroke(int btn, float smooth, long *up, long *mid, long *post) {
  long t_start = gl_record_translates, t_up;
  int i;
  cv_set_brush_setting(g_raw, S_SLOW_TRACKING, smooth, g_ca);
  g_now += 0.5;
  cv_on_mouse_down(g_raw, 200.0f, 200.0f, btn, 0, 0.5f, g_now, g_ca);
  for (i = 1; i <= 14; i++) {
    g_now += 0.008;
    cv_on_mouse_move(g_raw, 200.0f + 14.0f * (float)i, 200.0f + 20.0f * sinf(0.5f * (float)i), btn, 0, 0.5f, g_now, g_ca);
  }
  *mid = render_calls();
  g_now += 0.008;
  t_up = gl_record_translates;
  cv_on_mouse_up(g_raw, 200.0f + 14.0f * 14.0f, 200.0f + 20.0f * sinf(7.0f), btn, 0, g_now, g_ca);
  *up = gl_record_translates - t_up;
  *post = render_calls();
  return gl_record_translates - t_start;
}

/* Birakmada yumusatma yetismesi (canvas/stroke_queue.sats stroke_queue_catchup): SMOOTH = 0'da firca zaten birakma
 * noktasindadir, boya vurusu silgi vurusuyla (yetisme yok) ayni sayida dab cizer; SMOOTH = 3'te yetisme dab ekler ve ne
 * hareket tavanina ne dab_limit retine takilir. */
static void catch_up_checks(void) {
  long up_paint0, up_erase0, up_paint3, up_erase3, tot_paint3, tot_erase3, tot_paint0, tot_erase0;
  long mid_p0, post_p0, mid_e0, post_e0, mid_p3, post_p3, mid_e3, post_e3;
  CanvasRejects rj;
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, 2.0f, g_ca);
  cv_set_brush_setting(g_raw, S_HARDNESS, 0.8f, g_ca);
  cv_set_brush_setting(g_raw, S_ANTI_ALIASING, 1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_ACTUAL, 2.0f, g_ca);
  (void)cv_take_rejects(g_ca);
  tot_paint0 = smooth_stroke(1, 0.0f, &up_paint0, &mid_p0, &post_p0);
  tot_erase0 = smooth_stroke(3, 0.0f, &up_erase0, &mid_e0, &post_e0);
  check(tot_paint0 > 0 && up_paint0 > 0, "SMOOTH 0: vurus ve birakma dab cizer", up_paint0);
  check(up_paint0 == up_erase0 && tot_paint0 == tot_erase0,
        "SMOOTH 0: yetisme ek dab eklemez (boya == silgi, birakma dab'i)", up_paint0 - up_erase0);
  tot_paint3 = smooth_stroke(1, 3.0f, &up_paint3, &mid_p3, &post_p3);
  tot_erase3 = smooth_stroke(3, 3.0f, &up_erase3, &mid_e3, &post_e3);
  check(up_paint3 > up_erase3 && tot_paint3 > tot_erase3, "SMOOTH 3: yetisme dab ekler (boya > silgi, birakma dab'i)",
        up_paint3 - up_erase3);
  check(up_paint3 < MAX_DABS_PER_MOTION && tot_paint3 < MAX_DABS_PER_MOTION, "SMOOTH 3: yetisme dab tavaninin altinda",
        up_paint3);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "yetisme dab_limit retine takilmaz", rj.dab_limit);
  /* ham cizgi onizlemesi: boya vurusunda vurus ortasindaki kare (motor kalemin gerisinde) birakma sonrasi kareden cok GL
   * cagrisi tasir (SMOOTH 0'da da: spline penceresi iki noktayi bekletir); silgide onizleme yok, kare sayilari esit. */
  check(mid_p3 > post_p3 && mid_p0 > post_p0, "boya vurusu ortasinda onizleme cizilir, birakmadan sonra yok",
        mid_p3 - post_p3);
  check(mid_e3 == post_e3 && mid_e0 == post_e0, "silgi vurusunda onizleme cizilmez", mid_e3 - post_e3);
  check(mid_p3 - post_p3 > mid_p0 - post_p0, "SMOOTH 3'te kuyruk SMOOTH 0'dakinden uzun (daha cok onizleme cagrisi)",
        (mid_p3 - post_p3) - (mid_p0 - post_p0));
  check(gl_record_bad_translates == 0, "yetisme sonrasi tum otelemeler sonlu", gl_record_bad_translates);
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
  c = canvas_create(brush, g_ca);
  g_raw = c;
  cv_render(g_raw, 800, 600, g_ca); /* katman */

  /* yogun firca: kucuk yaricap, yaricap basina 1e6 dab */
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, -1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_BASIC, 0.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_SECOND, 0.0f, g_ca);
  cv_set_brush_setting(g_raw, S_DABS_ACTUAL, 1e6f, g_ca);
  cv_on_mouse_down(g_raw, 100.0f, 100.0f, 1, 0, 0.5f, g_now, g_ca);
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
  cv_on_mouse_up(g_raw, 220.0f, 140.0f, 1, 0, g_now, g_ca);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "normal boyamada ret yok", rj.dab_limit);

  /* yeni vurus */
  g_now += 0.1;
  cv_on_mouse_down(g_raw, 300.0f, 300.0f, 1, 0, 0.5f, g_now, g_ca);
  normal = 0;
  for (i = 1; i <= 20; i++) normal += moved(300.0f + 5.0f * (float)i, 300.0f - 3.0f * (float)i);
  cv_on_mouse_up(g_raw, 400.0f, 240.0f, 1, 0, g_now, g_ca);
  check(normal > 0 && normal < MAX_DABS_PER_MOTION, "yeni vurus normal boyar", normal);
  rj = cv_take_rejects(g_ca);
  check(rj.dab_limit == 0, "yeni vurusta ret yok", rj.dab_limit);
  check(gl_record_bad_translates == 0, "tum dab otelemeleri sonlu", gl_record_bad_translates);

  /* sinirsiz dab: yaricap 1000 (kirpilmis), sertlik 1, anti_aliasing 1e-5 -> 1 - final_h = 0 (eski +inf yaricap) */
  cv_set_brush_setting(g_raw, S_RADIUS_LOG, 9.0f, g_ca);
  cv_set_brush_setting(g_raw, S_HARDNESS, 1.0f, g_ca);
  cv_set_brush_setting(g_raw, S_ANTI_ALIASING, 1e-5f, g_ca);
  g_now += 0.1;
  cv_on_mouse_down(g_raw, 500.0f, 500.0f, 1, 0, 0.5f, g_now, g_ca);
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
  cv_on_mouse_up(g_raw, 700.0f, 620.0f, 1, 0, g_now, g_ca);
  check(normal > 0 && normal < MAX_DABS_PER_MOTION, "sinirsiz dab'dan sonra ayni vurus normal boyar", normal);
  check(gl_record_bad_translates == 0, "sinirsiz dab sonrasi tum otelemeler sonlu", gl_record_bad_translates);

  catch_up_checks();

  canvas_arena_free(g_ca);
  printf("dab_limit: %d iddia, %d FAIL\n", g_total, g_fail);
  return g_fail ? 1 : 0;
}
