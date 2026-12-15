/* tests/engine/engine_trace.c
 * Firca motoru altin testi (tests/engine/run.sh derler, kosar ve altin degerle karsilastirir).
 *
 * Motor saf cekirdektir: etki kaniti tutmaz ve cizmez (draw_engine/brush_view.sats adim arayuzu). Bu dosya
 * uygulamanin GL kabugunun (canvas/dab_driver.dats) yerine gecen KAYDEDICI surucudur: ayni adim dizisini
 * (stroke_kind -> restart | motion_begin, pending iken motion_step, motion_finish) kosar ve her dab'i tam float
 * bitleriyle (%a) yazar. Baglananlar yalniz draw_engine + brushes + sys birimleri ve sys/memalloc.c'dir; X11/GL
 * kutuphanesi ve canvas/ui/window/gl/x11 birimi YOKTUR (bagi kurulabiliyorsa motor GL'e dokunmuyor demektir).
 *
 * Senaryo deterministiktir: baslangic fircasi + 7 katalog grubunun ilk 4 fircasi (favoriler bos), boya ve silgi
 * kipleri (kip motoru etkilemez; satira yazilir), uzun/hizli hareketler, sifir/negatif dtime, sifir/negatif basinc,
 * yakinlastirma uclari, NaN/sonsuz koordinat, > 5 sn ara (yeniden baslatma). Cikti satirlari:
 *   s <x> <y> <basinc> <dtime> <zoom>          girdi ornegi
 *   dab <katman> <kip> <x> <y> <yaricap> <r> <g> <b> <opaklik> <sertlik> <aspect> <aci>
 *   apply <grup> <i> -> <ok>                     katalog fircasi yuklendi
 * Satir bicimi ve senaryo, refactor oncesi agacin (HEAD 1aa5340, motor dab'i kendisi cizerken) draw_dab_on
 * saplamasiyla uretilen izle bayt bayt aynidir; altin deger o izin SHA-256'sidir.
 * Son satir (stderr): `engine_trace dabs=N truncated=T` (sizinti denetimi surec sonunda LeakSanitizer'dir.
 * T, MAX_DABS_PER_MOTION tavaninda kesilen hareket sayisidir; bu senaryoda
 * 0 olmali: altin iz yalniz tavana ulasmayan hareketleri sabitler. Tavanin kendisi tests/canvas/dab_limit.c'de
 * gercek kabukla sinanir).
 * ENGINE_DL_LIST: dynload onekleri (betik uretilen C'den okur ve engine_dl.h olarak verir).
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

/* ATS kayitlarinin C karsiliklari (draw_engine/brush_view.sats `Dab`, `Motion`; alan sirasi bildirim sirasidir). */
typedef struct {
  float x, y, radius, r, g, b, opaque, hardness, aspect, angle;
  void *extent; /* DabExtent: (void *)0 = DabFinite, (void *)1 = DabUnbounded */
} Dab;
#define DAB_UNBOUNDED ((void *)1)
typedef struct {
  float target_x, target_y, pressure, viewzoom;
  double dtime_left;
  float dabs_moved, dabs_todo;
  void *step; /* StepTime: (void *)0 = StepReal, (void *)1 = StepSynthetic */
} Motion;
#define STEP_REAL ((void *)0)
typedef struct {
  Dab dab;
  Motion next;
} Step;

/* ext# motor yuzu (BRUSH_LIVE kaniti C'de silinir; BrushId = int, BrushArena = ptr, BrushGroup/StrokeKind = tag). */
void *brush_arena_new(void);
void brush_arena_free(void *ba);
/* minepaint_brush_new: BrushId(n) = int; arena kapasitesi ATS tarafinda statik on kosuldur (bos arenada 0 < BRUSH_CAP). */
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void minepaint_brush_reset(int b, void *ba);
/* catalog_apply_brush toplamdir (brushes/catalog.sats: indeks tipte grubun icinde, i < n); sonucu yoktur. */
void catalog_apply_brush(int b, void *g, int i, void *ba);
void *minepaint_brush_stroke_kind(int b, double dtime, void *ba);
void minepaint_brush_restart(int b, float x, float y, float pressure, void *ba);
Motion minepaint_brush_motion_begin(int b, float x, float y, float pressure, double dtime, float viewzoom, void *step, void *ba);
int minepaint_brush_motion_pending(Motion m);
Step minepaint_brush_motion_step(int b, Motion m, void *ba);
void minepaint_brush_motion_finish(int b, Motion m, void *ba);

#define STROKE_RESTART ((void *)0)
/* Uygulamadaki hareket basina dab tavani (canvas/dab_driver.sats MAX_DABS_PER_MOTION; spesifikasyon, yakit degil). */
#define MAX_DABS_PER_MOTION 65536

#define DL(n) void n(void);
#include "engine_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "engine_dl.h"
#undef DL

static long ndabs;
static long truncated;

/* Sinirsiz dab (DabUnbounded) yaricapi libmypaint ifadesinin degeri olan +inf olarak yazilir (eski motor bu dab'i
   min_fadeout / 0 = +inf yaricapla uretiyordu): satir bicimi degismez. */
static void record(int layer, int mode, const Dab *d) {
  float radius = d->extent == DAB_UNBOUNDED ? (float)INFINITY : d->radius;
  ndabs++;
  printf("dab %d %p %a %a %a %a %a %a %a %a %a %a\n", layer, (void *)(intptr_t)mode, d->x, d->y, radius, d->r, d->g,
         d->b, d->opaque, d->hardness, d->aspect, d->angle);
}

/* Kaydedici surucu: canvas/dab_driver.dats brush_stroke_draw'in GL'siz esi. Tavanda kesme kabuktakiyle aynidir:
   hareket motion_finish ile bitirilir ve firca yeniden baslatmaya isaretlenir (minepaint_brush_reset). */
static void sample(int b, int mode, float x, float y, float p, double dt, float vz, void *ba) {
  printf("s %a %a %a %a %a\n", x, y, p, dt, vz);
  if (minepaint_brush_stroke_kind(b, dt, ba) == STROKE_RESTART) {
    minepaint_brush_restart(b, x, y, p, ba);
  } else {
    Motion m = minepaint_brush_motion_begin(b, x, y, p, dt, vz, STEP_REAL, ba);
    long k = MAX_DABS_PER_MOTION;
    int cut = 0;
    while (minepaint_brush_motion_pending(m)) {
      Step s;
      if (k == 0) {
        cut = 1;
        break;
      }
      k--;
      s = minepaint_brush_motion_step(b, m, ba);
      record(0, mode, &s.dab);
      m = s.next;
    }
    minepaint_brush_motion_finish(b, m, ba);
    if (cut) {
      truncated++;
      minepaint_brush_reset(b, ba);
    }
  }
}

static void stroke(int b, int steps, float x0, float y0, int mode, void *ba) {
  int i;
  for (i = 0; i < steps; i++) {
    float x = x0 + 3.1f * (float)i;
    float y = y0 + 40.0f * sinf((float)i * 0.11f);
    float p = 0.2f + 0.6f * (float)((i * 37) % 100) / 100.0f;
    sample(b, mode, x, y, p, 0.016 + 0.001 * (double)(i % 5), 1.0f, ba);
  }
}

static void edge(int b, int mode, void *ba) {
  float nan = nanf(""), inf = (float)INFINITY;
  int i;
  sample(b, mode, 10.0f, 10.0f, 0.5f, 0.016, 1.0f, ba);
  sample(b, mode, 400.0f, 300.0f, 0.9f, 0.004, 1.0f, ba);                  /* uzun hizli sicrama */
  sample(b, mode, -300.0f, 800.0f, 1.0f, 0.001, 2.5f, ba);                 /* daha uzun, yakin */
  sample(b, mode, -2990.0f + 2690.0f, 4010.0f - 3200.0f, 0.0f, 0.0, 1.0f, ba);    /* sifir dtime, sifir basinc */
  sample(b, mode, -2980.0f + 2690.0f, 4020.0f - 3200.0f, 0.3f, -0.5, 1.0f, ba);   /* negatif dtime */
  sample(b, mode, -2970.0f + 2690.0f, 4030.0f - 3200.0f, -0.7f, 0.016, 0.01f, ba); /* negatif basinc, kucuk zoom */
  sample(b, mode, -2960.0f + 2690.0f, 4040.0f - 3200.0f, 0.4f, 0.016, 50.0f, ba);  /* buyuk zoom */
  for (i = 0; i < 12; i++) sample(b, mode, -270.0f + 1.0f * (float)i, 840.0f, 0.6f, 0.0005, 1.0f, ba); /* yavas */
  sample(b, mode, 1e6f, 1e6f, 0.5f, 6.0, 1.0f, ba);                        /* uzakta yeniden baslatma */
  sample(b, mode, 1e6f + 0.5f, 1e6f, 0.5f, 0.016, 1.0f, ba);
  sample(b, mode, nan, 50.0f, 0.5f, 0.016, 1.0f, ba);                      /* NaN koordinat */
  sample(b, mode, 60.0f, nan, 0.5f, 0.016, 1.0f, ba);
  sample(b, mode, 70.0f, 70.0f, nan, 0.016, 1.0f, ba);                     /* NaN basinc */
  sample(b, mode, 80.0f, 80.0f, 0.5f, 6.0, 1.0f, ba);                      /* > 5 sn ara: NaN durumu temizlenir */
  sample(b, mode, 90.0f, 85.0f, 0.5f, 0.016, 1.0f, ba);
  sample(b, mode, inf, 85.0f, 0.5f, 0.016, 1.0f, ba);                      /* sonsuz koordinat */
  sample(b, mode, 95.0f, 90.0f, 0.5f, 7.0, 1.0f, ba);
  sample(b, mode, 100.0f, 95.0f, 0.5f, 0.016, nan, ba);                    /* NaN zoom */
  sample(b, mode, 105.0f, 95.0f, 0.5f, 9.0, 1.0f, ba);
  for (i = 0; i < 20; i++)
    sample(b, mode, 105.0f + 150.0f * (float)i, 95.0f - 90.0f * (float)i, 0.8f, 0.002, 1.0f, ba);
}

int main(void) {
  void *ba;
  int b, g, i;
#define DL(n) n();
#include "engine_dl.h"
#undef DL
  ba = brush_arena_new();
  b = minepaint_brush_new(ba);
  minepaint_brush_apply_startup(b, ba);
  stroke(b, 200, 100.0f, 200.0f, 0, ba);
  stroke(b, 60, 300.0f, 100.0f, 1, ba);
  edge(b, 0, ba);
  for (g = 0; g < 8; g++) {
    if (g == 3) continue; /* favoriler: bos set */
    for (i = 0; i < 4; i++) {
      /* Senaryo yalniz gecerli (grup, indeks) ciftlerini yukler (i < 4 <= her grubun sayisi; favoriler atlanir):
         eski bool sonucu burada her zaman 1'di ve satir bicimi korunur. */
      catalog_apply_brush(b, (void *)(intptr_t)g, i, ba);
      printf("apply %d %d -> %d\n", g, i, 1);
      minepaint_brush_reset(b, ba);
      stroke(b, 70, 50.0f + 10.0f * (float)i, 150.0f + 20.0f * (float)g, (g + i) % 2, ba);
      minepaint_brush_reset(b, ba);
      edge(b, (g + i + 1) % 2, ba);
    }
  }
  minepaint_brush_apply_startup(b, ba);
  stroke(b, 50, 10.0f, 10.0f, 0, ba);
  brush_arena_free(ba);
  fflush(stdout);
  fprintf(stderr, "engine_trace dabs=%ld truncated=%ld\n", ndabs, truncated);
  return truncated ? 2 : 0;
}
