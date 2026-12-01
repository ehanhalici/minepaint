/* tests/ui/ui_trace.c
 * Kenar cubugu GL izi testi (tests/ui/run.sh derler, kosar ve tests/ui/golden.txt ile karsilastirir).
 *
 * Baglananlar: ui birimleri (src/ui altindaki her .dats) + saf moduller (draw_engine, brushes, effect) + sys birimleri +
 * tests/ui/ui_trace.dats (durum kutusu) + bu dosya + ortak kaydedici GL (tests/canvas/gl_record.c; canvas GL iz
 * testiyle ayni sahte kutuphane). libGL BAGLANMAZ: ui kaydedicide olmayan bir GL simgesi isteseydi baglama basarisiz
 * olurdu. canvas birimi de BAGLANMAZ: ui'nin cagirdigi cv_* islevleri burada kaydedicidir.
 *
 * Her GL cagrisi bir satirdir; float argumanlar tam bitleriyle (%a; -0 dahil) yazilir; cv_* ve senaryo satirlari
 * (`#` onekli) float'i bit deseniyle (%08x) yazar. Senaryo:
 * cesitli pencere/panel boyutlari, tum kaydirici degerleri (uclar, aralik disi, NaN, sonsuz, uzun bicim), ton/SV
 * imleci, renk ornegi secimleri, 8 sekmenin tum firca listesi (her firca adi en az bir kez cizilir: uygulamanin
 * cizebilecegi her glif), gizli kenar cubugu ve yuzen dugme solmasi, tiklama/surukleme/tekerlek olay dizileri ve
 * kenar cubugu uzerinde isabet taramasi. Son satir (stderr): `ui_trace lines=N gl_calls=G live_blocks=K` (N = senaryo/cv_* satiri, K = durum
 * birakildiktan sonra sayan ayiricinin canli blok sayisi; 0 olmali).
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "gl_record.h"

#define DL(n) void n(void);
#include "ui_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "ui_dl.h"
#undef DL

static long nlines;

static unsigned fb(float f) {
  unsigned u;
  memcpy(&u, &f, sizeof u);
  return u;
}

#define OUT(...) (nlines++, printf(__VA_ARGS__))

/* --- kaydedici canvas yuzu (canvas/canvas.sats; CanvasId = int, CanvasArena = ptr, BrushGroup = etiket) --- */
void cv_set_brush_color(int raw, float r, float g, float b, void *ca) {
  (void)ca;
  OUT("cv_set_brush_color %d %08x %08x %08x\n", raw, fb(r), fb(g), fb(b));
}
void cv_set_brush_setting(int raw, int id, float v, void *ca) {
  (void)ca;
  OUT("cv_set_brush_setting %d %d %08x\n", raw, id, fb(v));
}
void cv_apply_startup(int raw, void *ca) {
  (void)ca;
  OUT("cv_apply_startup %d\n", raw);
}
void cv_apply_catalog_brush(int raw, void *g, int i, void *ca) {
  (void)ca;
  OUT("cv_apply_catalog_brush %d %ld %d\n", raw, (long)(intptr_t)g, i);
}
float cv_get_brush_setting(int raw, int id, void *ca) {
  (void)ca;
  OUT("cv_get_brush_setting %d %d\n", raw, id);
  return 0.125f * (float)(id % 9) - 0.5f;
}

/* --- ui_trace.dats kutusu --- */
void *uibox_new(void);
void uibox_free(void *b);
void uibox_render(void *b, float sx, float sy, float sw, int sh);
void uibox_render_toggle(void *b, float win_w, double t);
int uibox_mouse_down(void *b, float mx, float my, int btn, int cr, void *ca);
int uibox_mouse_move(void *b, float mx, float my, int cr, void *ca);
int uibox_mouse_up(void *b, int cr, void *ca);
int uibox_wheel(void *b, float mx, float my, int dy);
void uibox_edge_hover(void *b, float mx, float my, float win_w, double t);
int uibox_click_toggle(void *b, float mx, float my, float win_w, double t);
void uibox_set_hsv(void *b, float h, float s, float v);
void uibox_set_rgb(void *b, float r, float g, float bl);
void uibox_set_slider(void *b, int k, float v);
void uibox_set_group(void *b, int g);
void uibox_set_scroll(void *b, int s);
void uibox_set_brush_sel(void *b, int code);
void uibox_set_swatch_sel(void *b, int code);
void uibox_set_pal(void *b, int i, int c, float v);
void uibox_set_shown(void *b, int shown);
int uibox_scroll(void *b);
float uibox_hsv_bits(void *b, int k);
int uibox_brush_count(int g);
int mp_mem_live_blocks(void);

#define CR 7
#define CA ((void *)0)

static void render(void *b, const char *what, float sx, float sw, int sh) {
  OUT("# render %s sx=%08x sw=%08x sh=%d\n", what, fb(sx), fb(sw), sh);
  uibox_render(b, sx, 0.0f, sw, sh);
  OUT("# scroll=%d\n", uibox_scroll(b));
}

static void state_line(void *b) {
  int k;
  OUT("# state");
  for (k = 0; k < 6; k++) OUT(" %08x", fb(uibox_hsv_bits(b, k)));
  OUT(" scroll=%d\n", uibox_scroll(b));
}

static void click(void *b, float mx, float my, int btn) {
  int r = uibox_mouse_down(b, mx, my, btn, CR, CA);
  OUT("# down %08x %08x %d -> %d\n", fb(mx), fb(my), btn, r);
}

static void drag(void *b, float mx, float my) {
  int r = uibox_mouse_move(b, mx, my, CR, CA);
  OUT("# move %08x %08x -> %d\n", fb(mx), fb(my), r);
}

static void up(void *b) {
  int r = uibox_mouse_up(b, CR, CA);
  OUT("# up dragging=%d\n", r);
}

static void geometries(void *b) {
  static const int shs[] = {0, 1, 300, 496, 577, 578, 595, 596, 597, 614, 768, 1080, 2000};
  static const float sxs[] = {0.0f, 774.0f, 1670.0f};
  size_t i, j;
  for (i = 0; i < sizeof shs / sizeof shs[0]; i++)
    for (j = 0; j < sizeof sxs / sizeof sxs[0]; j++) render(b, "geom", sxs[j], 250.0f, shs[i]);
  render(b, "wide", 500.0f, 300.0f, 900);
  render(b, "narrow", 100.0f, 200.0f, 700);
  render(b, "tiny", 0.0f, 30.0f, 650);
}

static void sliders(void *b) {
  float vals[] = {-3.0f, -2.0f, -1.8f, -0.0f, 0.0f, 0.1f, 0.5f, 1.0f, 1.2f, 1.8f, 2.0f, 3.0f, 6.0f, 6.0001f, 10.0f,
                  25.0f, 26.0f, 0.1234567f, 12345.678f, 1e30f, -1e30f, 1e-30f, nanf(""), -nanf(""),
                  (float)INFINITY, -(float)INFINITY};
  size_t i;
  int k;
  for (i = 0; i < sizeof vals / sizeof vals[0]; i++) {
    for (k = 0; k < 8; k++) uibox_set_slider(b, k, vals[i]);
    render(b, "sliders", 774.0f, 250.0f, 768);
  }
  /* karisik: her kaydirici farkli */
  for (k = 0; k < 8; k++) uibox_set_slider(b, k, 0.37f * (float)k - 1.1f);
  render(b, "sliders-mixed", 774.0f, 250.0f, 768);
}

static void colors(void *b) {
  static const float hsv[][3] = {{0.0f, 0.0f, 0.0f},   {1.0f, 1.0f, 1.0f},          {0.5f, 0.25f, 0.75f},
                                 {0.999f, 0.001f, 0.5f}, {1.0f / 6.0f, 1.0f, 0.0f}, {0.33f, 0.66f, 0.99f}};
  size_t i;
  for (i = 0; i < sizeof hsv / sizeof hsv[0]; i++) {
    uibox_set_hsv(b, hsv[i][0], hsv[i][1], hsv[i][2]);
    uibox_set_rgb(b, hsv[i][2], hsv[i][1], hsv[i][0]);
    uibox_set_swatch_sel(b, (int)i * 2 - 1);
    render(b, "color", 774.0f, 250.0f, 768);
  }
  uibox_set_pal(b, 3, 0, 0.4f);
  uibox_set_pal(b, 3, 1, 2.0f);
  uibox_set_pal(b, 3, 2, -1.0f);
  uibox_set_swatch_sel(b, 11);
  render(b, "palette", 774.0f, 250.0f, 768);
  uibox_set_swatch_sel(b, -1);
}

static void brush_lists(void *b) {
  static const int shs[] = {768, 1080, 600};
  int g;
  size_t j;
  for (g = 0; g < 8; g++) {
    int n = uibox_brush_count(g);
    uibox_set_group(b, g);
    for (j = 0; j < sizeof shs / sizeof shs[0]; j++) {
      int vis = (shs[j] - 578) / 18;
      int s;
      if (vis < 1) vis = 1;
      for (s = 0; s <= n + vis; s += vis) {
        uibox_set_scroll(b, s);
        uibox_set_brush_sel(b, (s + g) % (n > 0 ? n + 2 : 3) - 1);
        OUT("# group %d n=%d scroll-set=%d\n", g, n, s);
        render(b, "list", 774.0f, 250.0f, shs[j]);
      }
    }
    uibox_set_scroll(b, -5);
    render(b, "list-neg", 774.0f, 250.0f, 768);
  }
  uibox_set_group(b, 1);
  uibox_set_brush_sel(b, -1);
}

static void toggle(void *b) {
  static const double dts[] = {-0.1, 0.0, 0.3, 0.5, 0.7, 0.70001, 0.85, 0.99, 1.0, 1.0001, 5.0};
  static const float ws[] = {1024.0f, 1920.0f, 300.0f};
  size_t i, j;
  uibox_set_shown(b, 1);
  OUT("# toggle while shown\n");
  uibox_render_toggle(b, 1024.0f, 100.0);
  uibox_set_shown(b, 0);
  uibox_edge_hover(b, 1010.0f, 500.0f, 1024.0f, 100.0);
  for (j = 0; j < sizeof ws / sizeof ws[0]; j++)
    for (i = 0; i < sizeof dts / sizeof dts[0]; i++) {
      OUT("# toggle w=%08x dt=%a\n", fb(ws[j]), dts[i]);
      uibox_render_toggle(b, ws[j], 100.0 + dts[i]);
    }
  /* kenar bolgesi ve dugme tiklamasi */
  {
    static const float hx[] = {0.0f, 978.0f, 979.0f, 980.0f, 998.0f, 999.0f, 1000.0f, 1024.0f};
    static const float hy[] = {0.0f, 7.0f, 8.0f, 25.0f, 42.0f, 43.0f, 600.0f};
    size_t a, c;
    double t = 200.0;
    for (a = 0; a < sizeof hx / sizeof hx[0]; a++)
      for (c = 0; c < sizeof hy / sizeof hy[0]; c++) {
        t += 3.0;
        uibox_edge_hover(b, hx[a], hy[c], 1024.0f, t);
        OUT("# hover %08x %08x click-toggle -> %d\n", fb(hx[a]), fb(hy[c]),
            uibox_click_toggle(b, 990.0f, 20.0f, 1024.0f, t + 0.5));
        uibox_set_shown(b, 0);
      }
  }
  {
    static const float cx[] = {981.0f, 982.0f, 1000.0f, 1016.0f, 1017.0f};
    static const float cy[] = {9.0f, 10.0f, 25.0f, 40.0f, 41.0f};
    size_t a, c;
    for (a = 0; a < sizeof cx / sizeof cx[0]; a++)
      for (c = 0; c < sizeof cy / sizeof cy[0]; c++) {
        uibox_edge_hover(b, 1020.0f, 300.0f, 1024.0f, 500.0);
        OUT("# toggle-click %08x %08x -> %d\n", fb(cx[a]), fb(cy[c]),
            uibox_click_toggle(b, cx[a], cy[c], 1024.0f, 500.2));
        uibox_set_shown(b, 0);
      }
  }
  uibox_set_shown(b, 1);
}

static void events(void *b) {
  int i;
  /* renk ornekleri */
  for (i = 0; i < 12; i++) {
    click(b, 75.0f + 27.0f * (float)(i % 6) + 11.0f, 55.0f + 25.0f * (float)(i / 6) + 10.0f, 1);
    up(b);
  }
  state_line(b);
  render(b, "after-swatch", 774.0f, 250.0f, 768);
  /* ton: tik + surukleme (iz disina tasar) */
  click(b, 120.0f, 125.0f, 1);
  for (i = -3; i <= 30; i++) drag(b, 10.0f * (float)i, 300.0f);
  up(b);
  state_line(b);
  render(b, "after-hue", 774.0f, 250.0f, 768);
  /* SV */
  click(b, 50.0f, 160.0f, 1);
  for (i = -3; i <= 30; i++) drag(b, 9.0f * (float)i, 130.0f + 4.0f * (float)i);
  up(b);
  state_line(b);
  render(b, "after-sv", 774.0f, 250.0f, 768);
  /* kaydiricilar: her satir, uclar ve surukleme */
  for (i = 0; i < 8; i++) {
    float y = 242.0f + 30.0f * (float)i + 15.0f;
    click(b, 15.0f + 31.0f * (float)i, y, 1);
    drag(b, -50.0f, y);
    drag(b, 400.0f, y);
    drag(b, 20.0f + 26.25f * (float)i, y);
    up(b);
    render(b, "after-slider", 774.0f, 250.0f, 768);
  }
  /* sekmeler ve liste */
  for (i = 0; i < 8; i++) {
    click(b, 16.0f + 54.0f * (float)(i % 4) + 25.0f, 516.0f + 26.0f * (float)(i / 4) + 11.0f, 1);
    up(b);
    click(b, 30.0f, 568.0f + 18.0f * (float)i + 9.0f, 1);
    up(b);
    OUT("# wheel %d\n", uibox_wheel(b, 100.0f, 600.0f, 3));
    OUT("# wheel %d\n", uibox_wheel(b, 100.0f, 600.0f, -1));
    render(b, "after-tab", 774.0f, 250.0f, 768);
  }
  /* sifirlama, sag tus, daraltma */
  click(b, 200.0f, 500.0f, 1);
  up(b);
  state_line(b);
  click(b, 200.0f, 500.0f, 3);
  click(b, 225.0f, 20.0f, 1);
  OUT("# after collapse\n");
  render(b, "after-collapse", 774.0f, 250.0f, 768);
  uibox_set_shown(b, 1);
}

/* Isabet taramasi: her noktada tik (durum degisir; deterministik) + birakma; tekerlek ayrica taranir. */
static void sweep(void *b) {
  float x, y;
  for (y = -4.0f; y <= 800.0f; y += 3.5f)
    for (x = -6.0f; x <= 256.0f; x += 4.0f) {
      int r = uibox_mouse_down(b, x, y, 1, CR, CA);
      int d = uibox_mouse_up(b, CR, CA);
      OUT("# hit %08x %08x -> %d %d\n", fb(x), fb(y), r, d);
      uibox_set_shown(b, 1);
    }
  state_line(b);
  for (y = 470.0f; y <= 800.0f; y += 7.0f)
    for (x = 0.0f; x <= 250.0f; x += 5.0f) OUT("# wheelhit %08x %08x -> %d\n", fb(x), fb(y), uibox_wheel(b, x, y, 1));
  render(b, "after-sweep", 774.0f, 250.0f, 768);
}

int main(void) {
  void *b;
  int live;
#define DL(n) n();
#include "ui_dl.h"
#undef DL
  b = uibox_new();
  render(b, "initial", 774.0f, 250.0f, 768);
  geometries(b);
  sliders(b);
  colors(b);
  brush_lists(b);
  toggle(b);
  events(b);
  sweep(b);
  uibox_free(b);
  live = mp_mem_live_blocks();
  fflush(stdout);
  fprintf(stderr, "ui_trace lines=%ld gl_calls=%ld live_blocks=%d\n", nlines, gl_record_calls, live);
  return live == 0 ? 0 : 1;
}
