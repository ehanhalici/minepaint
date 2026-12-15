/* tests/engine/aa_unbounded.c
 * Anti-alias paydasi spesifikasyon testi (tests/engine/run.sh derler ve kosar; altin izden bagimsizdir).
 *
 * libmypaint ifadesi final_r = min_fadeout / (1 - final_h) binary32'de sifira bolebilir: yaricap buyuk, sertlik 1 ve
 * anti_aliasing cok kucukken (opt - min/2) / (opt + min/2) 1.0'a yuvarlanir. Eski motor bu dab'i +inf yaricapla
 * uretiyordu; motor artik bolme yapmaz ve dab'i tipli olarak sinirsiz isaretler (draw_engine/brush_view.sats
 * DabExtent: DabUnbounded, radius = min_fadeout, hardness = 1). Beklenen:
 *   1. yaricap 1000 (kirpilmis), sertlik 1, anti_aliasing 1e-5 ile her dab DabUnbounded, sertlik 1, radius 1e-5;
 *   2. ayni vurusta anti_aliasing 1'e donunce dab'lar DabFinite ve yaricaplari sonlu ve pozitif;
 *   3. firca arenasi birakilinca canli blok 0.
 * Her iddia `ok   ...` ya da `FAIL ...` satiri yazar; cikis kodu FAIL varsa 1.
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>

typedef struct {
  float x, y, radius, r, g, b, opaque, hardness, aspect, angle;
  void *extent; /* DabExtent: (void *)0 = DabFinite, (void *)1 = DabUnbounded */
} Dab;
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

void *brush_arena_new(void);
void brush_arena_free(void *ba);
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void minepaint_brush_set_base_value(int b, void *id, float v, void *ba);
void *minepaint_brush_stroke_kind(int b, double dtime, void *ba);
void minepaint_brush_restart(int b, float x, float y, float pressure, void *ba);
Motion minepaint_brush_motion_begin(int b, float x, float y, float pressure, double dtime, float viewzoom, void *step, void *ba);
int minepaint_brush_motion_pending(Motion m);
Step minepaint_brush_motion_step(int b, Motion m, void *ba);
void minepaint_brush_motion_finish(int b, Motion m, void *ba);

#define DL(n) void n(void);
#include "engine_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "engine_dl.h"
#undef DL

#define STROKE_RESTART ((void *)0)
#define DAB_FINITE ((void *)0)
#define DAB_UNBOUNDED ((void *)1)
/* SettingId etiketleri (draw_engine/setting_id.dats setting_ix sirasi). */
#define SET_RADIUS_LOG ((void *)3)
#define SET_HARDNESS ((void *)4)
#define SET_ANTI_ALIASING ((void *)6)

static int g_total, g_fail;
static void check(int cond, const char *what, long got) {
  g_total++;
  if (!cond) g_fail++;
  printf("%s aa_unbounded: %s (%ld)\n", cond ? "ok  " : "FAIL", what, got);
}

/* Bir ornek isler; dab'lari sinifa gore sayar. bad: beklenen sinifa uymayan dab sayisi. */
static long n_unbounded, n_finite, n_bad_unbounded, n_bad_finite;
static void sample(int b, float x, float y, double dt, void *ba) {
  if (minepaint_brush_stroke_kind(b, dt, ba) == STROKE_RESTART) {
    minepaint_brush_restart(b, x, y, 0.5f, ba);
    return;
  }
  {
    Motion m = minepaint_brush_motion_begin(b, x, y, 0.5f, dt, 1.0f, STEP_REAL, ba);
    long k = 65536;
    while (minepaint_brush_motion_pending(m) && k-- > 0) {
      Step s = minepaint_brush_motion_step(b, m, ba);
      if (s.dab.extent == DAB_UNBOUNDED) {
        n_unbounded++;
        if (!(s.dab.hardness == 1.0f && s.dab.radius == 1e-5f)) n_bad_unbounded++;
      } else {
        n_finite++;
        if (!(s.dab.extent == DAB_FINITE && isfinite(s.dab.radius) && s.dab.radius > 0.0f)) n_bad_finite++;
      }
      m = s.next;
    }
    minepaint_brush_motion_finish(b, m, ba);
  }
}

int main(void) {
  void *ba;
  int b, i;
#define DL(n) n();
#include "engine_dl.h"
#undef DL
  ba = brush_arena_new();
  b = minepaint_brush_new(ba);
  minepaint_brush_apply_startup(b, ba);
  minepaint_brush_set_base_value(b, SET_RADIUS_LOG, 9.0f, ba);
  minepaint_brush_set_base_value(b, SET_HARDNESS, 1.0f, ba);
  minepaint_brush_set_base_value(b, SET_ANTI_ALIASING, 1e-5f, ba);
  for (i = 0; i < 40; i++) sample(b, 100.0f + 40.0f * (float)i, 100.0f, 0.016, ba);
  check(n_unbounded > 0 && n_finite == 0, "anti-alias paydasi 0: her dab DabUnbounded", n_unbounded);
  check(n_bad_unbounded == 0, "sinirsiz dab: sertlik 1, radius = min_fadeout", n_bad_unbounded);
  n_unbounded = n_finite = 0;
  minepaint_brush_set_base_value(b, SET_ANTI_ALIASING, 1.0f, ba);
  for (i = 40; i < 80; i++) sample(b, 100.0f + 40.0f * (float)i, 100.0f, 0.016, ba);
  check(n_finite > 0 && n_unbounded == 0, "anti_aliasing 1: ayni vurus DabFinite dab uretir", n_finite);
  check(n_bad_finite == 0, "sonlu dab: yaricap sonlu ve pozitif", n_bad_finite);
  brush_arena_free(ba);
  printf("aa_unbounded: %d iddia, %d FAIL\n", g_total, g_fail);
  return g_fail ? 1 : 0;
}
