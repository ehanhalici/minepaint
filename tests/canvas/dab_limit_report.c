/* tests/canvas/dab_limit_report.c
 * dab_limit uctan uca: GERCEK canvas + motor (kaydedici GL, GL ciktisi susturulur) uzerinde tek bir asiri yogun hareket
 * MAX_DABS_PER_MOTION tavanina ulasir; kare sonu raporu (tests/canvas/limit_report.dats: kabugun kare raporuyla ayni
 * saf yol, window/step_pure.sats frame_reject_kind_at + frame_reject_due + frame_reject_line) TAM bir satir yazar:
 *   {"level":"warn","event":"dab_limit","status":"rejected","reason":"max_dabs_per_motion","fallback":"truncate_motion"}
 * sonraki kare hic satir yazmaz (bayrak okununca temizlenir) ve tavana ulasmayan normal boyama kare raporu da bostur.
 * Ayni yoldan gecmis tasmasi: tek vurus PATCH_CAP'ten fazla 64x64 blok degistirir -> history_overflow satiri TAM bir kez.
 * tests/canvas/run.sh derler: canvas + motor + sys birimlerine ek olarak ui (render haric), window/step_pure,
 * window/input, win_x11/xi2_pure ve effect/need baglanir; X/GL kabugu (window/events.dats, window.dats, xi2.dats) YOKTUR.
 * Kapsam disi kalan tek katman: kabugun log_error cagrisi (stderr'e yazma) ve kare retlerinin World kutusundan okunmasi.
 * Her iddia `ok   ...` ya da `FAIL ...` satiri yazar; cikis kodu FAIL varsa 1.
 */
#include <stdio.h>
#include <string.h>

#include "gl_record.h"

void *brush_arena_new(void);
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void *canvas_arena_new(void *ba);
void canvas_arena_free(void *ca);
/* cizim ara katmani (gfx/gfx.sats; GFX_IO kaniti silinir) */
void *gfx_new(void);
void gfx_free(void *g);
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
void limit_report_frame(void *ca);

#define DL(n) void n(void);
#include "limit_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "limit_dl.h"
#undef DL

#define MAX_DABS_PER_MOTION 65536L
enum {
  S_RADIUS_LOG = 3, S_DABS_BASIC = 7, S_DABS_ACTUAL = 8, S_DABS_SECOND = 9, S_SLOW_TRACKING = 31, S_SLOW_PER_DAB = 32
};
static void *g_gfx;
static const char *const DAB_LIMIT_LINE =
    "{\"level\":\"warn\",\"event\":\"dab_limit\",\"status\":\"rejected\",\"reason\":\"max_dabs_per_motion\","
    "\"fallback\":\"truncate_motion\"}";

static int g_total, g_fail;
static void check(int cond, const char *what, long got) {
  g_total++;
  if (!cond) g_fail++;
  printf("%s dab_limit_report: %s (%ld)\n", cond ? "ok  " : "FAIL", what, got);
}

/* Kare raporunun yazdigi satirlar (kabukta LOG_IO log_error). */
static const char *const HIST_OVERFLOW_LINE =
    "{\"level\":\"warn\",\"event\":\"history_overflow\",\"status\":\"rejected\",\"reason\":\"stroke_exceeds_patch_pool\","
    "\"fallback\":\"clear_history\"}";
static int g_lines, g_limit_lines, g_hist_lines;
void limit_report_log(const char *line) {
  g_lines++;
  if (strcmp(line, DAB_LIMIT_LINE) == 0) g_limit_lines++;
  if (strcmp(line, HIST_OVERFLOW_LINE) == 0) g_hist_lines++;
  printf("     log %s\n", line);
}
static void frame(void *ca) {
  g_lines = 0;
  g_limit_lines = 0;
  g_hist_lines = 0;
  limit_report_frame(ca);
}

int main(void) {
  void *ba, *ca;
  int b, raw;
  long t0, d;
  double now = 50.0;
#define DL(n) n();
#include "limit_dl.h"
#undef DL
  gl_record_mute = 1;
  ba = brush_arena_new();
  b = minepaint_brush_new(ba);
  minepaint_brush_apply_startup(b, ba);
  ca = canvas_arena_new(ba);
  g_gfx = gfx_new();
  raw = canvas_create(b, ca);
  cv_render(raw, 800, 600, ca, g_gfx);

  /* yogun firca: kucuk yaricap, yaricap basina 1e6 dab (dab_limit.c ile ayni) */
  cv_set_brush_setting(raw, S_RADIUS_LOG, -1.0f, ca);
  cv_set_brush_setting(raw, S_DABS_BASIC, 0.0f, ca);
  cv_set_brush_setting(raw, S_DABS_SECOND, 0.0f, ca);
  cv_set_brush_setting(raw, S_DABS_ACTUAL, 1e6f, ca);
  cv_on_mouse_down(raw, 100.0f, 100.0f, G_PAINT, 0.5f, now, ca, g_gfx);
  t0 = gl_record_translates;
  now += 0.005;
  cv_on_mouse_move(raw, 100.5f, 100.0f, G_PAINT, 0.5f, now, ca, g_gfx);
  now += 0.005;
  cv_on_mouse_move(raw, 101.0f, 100.0f, G_PAINT, 0.5f, now, ca, g_gfx);
  now += 0.005;
  cv_on_mouse_move(raw, 101.5f, 100.0f, G_PAINT, 0.5f, now, ca, g_gfx); /* tek dev hareket: tavan */
  d = gl_record_translates - t0;
  check(d == MAX_DABS_PER_MOTION, "dev hareket tam MAX_DABS_PER_MOTION dab cizdi", d);
  frame(ca);
  check(g_lines == 1 && g_limit_lines == 1, "kare raporu dab_limit satirini TAM bir kez yazdi", g_limit_lines);
  frame(ca);
  check(g_lines == 0, "sonraki kare raporu bos (bayrak okununca temizlendi)", g_lines);

  /* normal yogunluk: tavana ulasmaz, kare raporu bos */
  cv_set_brush_setting(raw, S_DABS_ACTUAL, 2.0f, ca);
  cv_set_brush_setting(raw, S_RADIUS_LOG, 2.0f, ca);
  for (b = 1; b <= 10; b++) {
    now += 0.005;
    cv_on_mouse_move(raw, 102.0f + 6.0f * (float)b, 100.0f + 2.0f * (float)b, G_PAINT, 0.5f, now, ca, g_gfx);
  }
  cv_on_mouse_up(raw, 170.0f, 120.0f, G_PAINT, now, ca, g_gfx);
  frame(ca);
  check(g_lines == 0, "normal boyamada kare raporu bos", g_lines);

  /* history_overflow: tek vurus gecmis havuzunun (PATCH_CAP = 16384 yama, yama = 64x64 blok) tamamindan fazla blok
     degistirir: x -60000 .. 60000 arasi 24 gecis (her gecis ~1875 blok, gecisler 40 piksel arayla). Kare raporu
     history_overflow satirini TAM bir kez yazar (dab tavanina ulasilmaz), sonraki kare bos. Yumusatma (slow tracking)
     kapali: aksi halde firca dev hareketleri izlemez ve vurus az blok degistirir. */
  cv_set_brush_setting(raw, S_RADIUS_LOG, 2.0f, ca);
  cv_set_brush_setting(raw, S_DABS_ACTUAL, 1.0f, ca);
  cv_set_brush_setting(raw, S_SLOW_TRACKING, 0.0f, ca);
  cv_set_brush_setting(raw, S_SLOW_PER_DAB, 0.0f, ca);
  now += 1.0;
  cv_on_mouse_down(raw, -60000.0f, 0.0f, G_PAINT, 0.5f, now, ca, g_gfx);
  for (b = 0; b < 24; b++) {
    now += 0.005;
    cv_on_mouse_move(raw, (b % 2) ? -60000.0f : 60000.0f, 40.0f * (float)b, G_PAINT, 0.5f, now, ca, g_gfx);
  }
  cv_on_mouse_up(raw, -60000.0f, 40.0f * 23.0f, G_PAINT, now, ca, g_gfx);
  frame(ca);
  check(g_lines == 1 && g_hist_lines == 1,
        "gecmis havuzunu asan vurus: kare raporu history_overflow satirini TAM bir kez yazdi", g_hist_lines);
  frame(ca);
  check(g_lines == 0, "sonraki kare raporu bos (gecmis tasma bayragi okununca temizlendi)", g_lines);

  canvas_arena_free(ca);
  gfx_free(g_gfx);
  printf("dab_limit_report: %d iddia, %d FAIL\n", g_total, g_fail);
  return g_fail ? 1 : 0;
}
