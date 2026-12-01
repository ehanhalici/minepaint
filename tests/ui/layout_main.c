/* tests/ui/layout_main.c
 * GL'siz yerlesim testi (tests/ui/run.sh derler ve kosar). Baglananlar: GL yorumlayicisi (src/ui/render_gl.dats)
 * DISINDAKI ui birimleri + saf moduller + sys + tests/ui/layout_test.dats + bu dosya. GL kaydedicisi ve -lGL YOKTUR:
 * saf bir ui birimi bir gl* simgesi isteseydi baglama basarisiz olurdu. ui'nin cagirdigi cv_* islevleri burada
 * yalniz sayilir (canvas birimi yok).
 *
 * Denetimler (her biri bir `ok`/`FAIL` satiri):
 *   1. isabet <-> cizim: her widget'in cizim dikdortgeni (layout.sats, panel kokeni 0, genislik 250) sahnenin bir
 *      dolgu/cerceve komutunda AYNEN vardir ve dikdortgenin icindeki (kenarlar dahil) her ornek nokta o widget'a
 *      isabet eder (kaydirici basparmaklari dahil); yuzen dugme ve kenar bolgesi, liste penceresi ve tekerlek.
 *   2. glif katlamasi: kucuk harf buyuk harfle ayni, 128 ve ustu glifsiz, bilinen glif sutunlari; metin sahnesi
 *      yalniz kurulu bitler icin (x + sutun * olcek, y + satir * olcek) noktasi verir.
 *   3. durum birakildiktan sonra sayan ayiricida 0 canli blok.
 * Son satir: `layout_test ok checks=N live_blocks=0` (hata varsa `layout_test FAIL ...`, cikis 1).
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define DL(n) void n(void);
#include "ui_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "ui_dl.h"
#undef DL

typedef struct {
  float x, y, w, h;
} Rect;

/* --- ATS tarafi (layout_test.dats); REC kaniti C'de silinir --- */
void lt_scene(float sx, float sw, int sh, int swatch, int group, int scroll, int brush);
void lt_toggle(float win_w, double now, double hover);
void lt_text(float x, float y, float scale, const char *s);
int lt_probe(float mx, float my, int ph, int scroll, int n);
int lt_hit_toggle(float mx, float my, float win_w);
int lt_hit_edge(float mx, float my, float win_w);
int lt_hit_window(float mx, float my, float sh);
Rect lt_rect_collapse(float right);
Rect lt_rect_swatch(float ox, int i);
Rect lt_rect_hue(float ox, float sw);
Rect lt_rect_sv(float ox, float sw);
Rect lt_rect_track(float ox, float sw, int i);
Rect lt_rect_reset(float ox);
Rect lt_rect_tab(float ox, int t);
Rect lt_rect_row(float ox, int row);
Rect lt_rect_toggle(float win_w);
Rect lt_rect_panel(float ox, float sw, float sh);
int lt_list_visible(int sh);
int lt_brush_count(int g);
int lt_glyph_col(int code, int col);
int mp_mem_live_blocks(void);

/* --- canvas yuzu: yalniz sayilir (sahne canvas'a dokunmaz; isabet sinamasi uygulamaz) --- */
static long cv_calls;
void cv_set_brush_color(int raw, float r, float g, float b, void *ca) {
  (void)raw, (void)r, (void)g, (void)b, (void)ca;
  cv_calls++;
}
void cv_set_brush_setting(int raw, int id, float v, void *ca) {
  (void)raw, (void)id, (void)v, (void)ca;
  cv_calls++;
}
void cv_apply_startup(int raw, void *ca) {
  (void)raw, (void)ca;
  cv_calls++;
}
void cv_apply_catalog_brush(int raw, void *g, int i, void *ca) {
  (void)raw, (void)g, (void)i, (void)ca;
  cv_calls++;
}
float cv_get_brush_setting(int raw, int id, void *ca) {
  (void)raw, (void)id, (void)ca;
  cv_calls++;
  return 0.0f;
}

/* --- komut kaydedicisi --- */
enum { T_STATE, T_PSIZE, T_FILL, T_FRAME, T_BEGIN, T_COLOR3, T_COLOR4, T_VERTEX, T_END };
enum { P_QUADS, P_QSTRIP, P_FAN, P_POINTS };
typedef struct {
  int tag, prim;
  float x0, y0, x1, y1, r, g, b, a;
} Cmd;
#define MAXCMD 200000
static Cmd cmds[MAXCMD];
static int ncmd;
static int overflow;

void lt_emit(int tag, int prim, float x0, float y0, float x1, float y1, float r, float g, float b, float a) {
  Cmd c;
  if (ncmd >= MAXCMD) {
    overflow = 1;
    return;
  }
  c.tag = tag, c.prim = prim, c.x0 = x0, c.y0 = y0, c.x1 = x1, c.y1 = y1, c.r = r, c.g = g, c.b = b, c.a = a;
  cmds[ncmd++] = c;
}

static long checks, fails;

static void check(int ok, const char *what, int a, int b) {
  checks++;
  if (!ok) {
    fails++;
    printf("FAIL %s (%d, %d)\n", what, a, b);
  }
}

/* Sahne bu dikdortgeni dolgu ya da cerceve olarak cizdi mi (koseler bit bit). */
static int drawn(Rect r) {
  int i;
  float x1 = r.x + r.w, y1 = r.y + r.h;
  for (i = 0; i < ncmd; i++)
    if ((cmds[i].tag == T_FILL || cmds[i].tag == T_FRAME) && cmds[i].x0 == r.x && cmds[i].y0 == r.y &&
        cmds[i].x1 == x1 && cmds[i].y1 == y1)
      return 1;
  return 0;
}

/* Dikdortgen icindeki 7x7 ornek nokta (kenarlar dahil) beklenen isabeti verir mi. */
static void hits_inside(Rect r, int expect, int ph, int scroll, int n, const char *what, int idx) {
  int a, b;
  for (a = 0; a <= 6; a++)
    for (b = 0; b <= 6; b++) {
      float mx = r.x + r.w * (float)a / 6.0f, my = r.y + r.h * (float)b / 6.0f;
      if (a == 6) mx = r.x + r.w;
      if (b == 6) my = r.y + r.h;
      check(lt_probe(mx, my, ph, scroll, n) == expect, what, idx, a * 10 + b);
    }
}

static void widget(Rect r, int expect, int ph, int scroll, int n, const char *what, int idx) {
  check(drawn(r), what, idx, -1);
  hits_inside(r, expect, ph, scroll, n, what, idx);
}

static void hit_vs_render(void) {
  const int sh = 768;
  const float sw = 250.0f;
  int i, g, n = 0, vis;
  /* 10'dan cok fircasi olan ilk grup: gorunen tum satirlar dolu */
  for (g = 0; g < 8; g++) {
    n = lt_brush_count(g);
    if (n > 20) break;
  }
  check(g < 8, "en az bir grupta 20+ firca", g, n);
  vis = lt_list_visible(sh);
  check(vis == 10, "list_visible(768) = 10", vis, 0);
  ncmd = 0;
  lt_scene(0.0f, sw, sh, 3, g, 0, 2);
  check(!overflow, "komut tamponu yetti", ncmd, MAXCMD);
  widget(lt_rect_collapse(0.0f + sw), 1000, sh, 0, n, "daraltma", 0);
  for (i = 0; i < 12; i++) widget(lt_rect_swatch(0.0f, i), 2000 + i, sh, 0, n, "renk ornegi", i);
  widget(lt_rect_hue(0.0f, sw), 3000, sh, 0, n, "ton", 0);
  widget(lt_rect_sv(0.0f, sw), 4000, sh, 0, n, "sv", 0);
  for (i = 0; i < 8; i++) {
    Rect t = lt_rect_track(0.0f, sw, i);
    int k;
    widget(t, 5000 + i, sh, 0, n, "kaydirici izi", i);
    /* basparmak dairesi (yaricap 5, iz ortasinin 2 piksel alti) her oran icin satira isabet eder */
    for (k = 0; k <= 10; k++) {
      float cx = t.x + ((float)k / 10.0f) * t.w, cy = t.y + 2.0f;
      Rect th;
      th.x = cx - 5.0f, th.y = cy - 5.0f, th.w = 10.0f, th.h = 10.0f;
      hits_inside(th, 5000 + i, sh, 0, n, "kaydirici basparmagi", i * 100 + k);
    }
  }
  widget(lt_rect_reset(0.0f), 6000, sh, 0, n, "sifirla", 0);
  for (i = 0; i < 8; i++) widget(lt_rect_tab(0.0f, i), 7000 + i, sh, 0, n, "sekme", i);
  /* satir 2 secili (dolgu cizilir); tum gorunen satirlar: secili olmayanlarda dolgu yok, isabet yine dogru */
  for (i = 0; i < vis; i++) {
    Rect r = lt_rect_row(0.0f, i);
    if (i == 2) check(drawn(r), "secili firca satiri dolgusu", i, -1);
    hits_inside(r, 8000 + i, sh, 0, n, "firca satiri", i);
    hits_inside(r, 8000 + i + 5, sh, 5, n, "firca satiri (kaydirma 5)", i);
  }
  /* liste penceresi: cizilen panelin her noktasi tekerlek bolgesinde */
  {
    Rect p = lt_rect_panel(0.0f, sw, (float)sh);
    int a, b;
    check(drawn(p), "firca paneli", 0, -1);
    for (a = 0; a <= 8; a++)
      for (b = 0; b <= 8; b++)
        check(lt_hit_window(p.x + p.w * (float)a / 8.0f, p.y + p.h * (float)b / 8.0f, (float)sh), "tekerlek bolgesi", a, b);
  }
  /* bos alan: baslik ve panel arka plani hicbir widget'a isabet etmez */
  check(lt_probe(5.0f, 5.0f, sh, 0, n) == 0, "bos alan (5,5)", 0, 0);
  check(lt_probe(100.0f, 30.0f, sh, 0, n) == 0, "baslik", 0, 0);
  check(lt_probe(100.0f, 500.0f, sh, 0, n) == 0, "FIRCALAR basligi", 0, 0);
}

static void toggle_vs_render(void) {
  static const float ws[] = {300.0f, 1024.0f, 1920.0f};
  size_t j;
  for (j = 0; j < sizeof ws / sizeof ws[0]; j++) {
    Rect r = lt_rect_toggle(ws[j]);
    int a, b;
    ncmd = 0;
    lt_toggle(ws[j], 10.5, 10.0);
    check(drawn(r), "yuzen dugme cizildi", (int)j, -1);
    for (a = 0; a <= 6; a++)
      for (b = 0; b <= 6; b++) {
        float mx = r.x + r.w * (float)a / 6.0f, my = r.y + r.h * (float)b / 6.0f;
        if (a == 6) mx = r.x + r.w;
        if (b == 6) my = r.y + r.h;
        check(lt_hit_toggle(mx, my, ws[j]), "yuzen dugme isabeti", (int)j, a * 10 + b);
        check(lt_hit_edge(mx, my, ws[j]), "dugme kenar bolgesinde (gezinme acik kalir)", (int)j, a * 10 + b);
      }
    ncmd = 0;
    lt_toggle(ws[j], 12.0, 10.0);
    check(ncmd == 0, "gezinme penceresi kapaliyken komut yok", (int)j, ncmd);
  }
}

static int popcount7(int bits) {
  int k, c = 0;
  for (k = 0; k < 7; k++) c += (bits >> k) & 1;
  return c;
}

static void glyphs(void) {
  static const int A[5] = {0x7c, 0x12, 0x11, 0x12, 0x7c};
  static const int Z0[5] = {0x3e, 0x51, 0x49, 0x45, 0x3e};
  int code, col, i;
  for (code = 0; code < 256; code++) {
    int ok = lt_glyph_col(code, 0) >= 0;
    check(ok == (code < 128), "glif yalniz ASCII", code, ok);
    if (code >= 'a' && code <= 'z')
      for (col = 0; col < 5; col++)
        check(lt_glyph_col(code, col) == lt_glyph_col(code - 32, col), "kucuk harf buyuge katlanir", code, col);
  }
  for (col = 0; col < 5; col++) {
    check(lt_glyph_col('A', col) == A[col], "glif A", col, lt_glyph_col('A', col));
    check(lt_glyph_col('0', col) == Z0[col], "glif 0", col, lt_glyph_col('0', col));
  }
  /* metin sahnesi: renk, nokta ilkeli, kurulu bitler, son */
  {
    const char *s = "A0az?";
    float x = 10.0f, y = 20.0f, scale = 1.5f;
    int want = 0, k = 2, ci;
    ncmd = 0;
    lt_text(x, y, scale, s);
    check(ncmd >= 3 && cmds[0].tag == T_COLOR3 && cmds[1].tag == T_BEGIN && cmds[1].prim == P_POINTS &&
              cmds[ncmd - 1].tag == T_END, "metin komut cercevesi", ncmd, 0);
    for (ci = 0; s[ci]; ci++) {
      float cur_x = x;
      for (i = 0; i < ci; i++) cur_x += 7.0f * scale;
      for (col = 0; col < 5; col++) {
        int bits = lt_glyph_col((unsigned char)s[ci], col), row;
        if (bits < 0) continue;
        want += popcount7(bits);
        for (row = 0; row < 7; row++) {
          if (!((bits >> row) & 1)) continue;
          check(k < ncmd - 1 && cmds[k].tag == T_VERTEX && cmds[k].x0 == cur_x + (float)col * scale &&
                    cmds[k].y0 == y + (float)row * scale, "glif pikseli", ci, col * 10 + row);
          k++;
        }
      }
    }
    check(ncmd == want + 3, "metin nokta sayisi = kurulu bit sayisi", ncmd, want + 3);
  }
}

int main(void) {
  int live;
#define DL(n) n();
#include "ui_dl.h"
#undef DL
  hit_vs_render();
  toggle_vs_render();
  glyphs();
  check(cv_calls == 0, "isabet sinamasi canvas'a dokunmaz", (int)cv_calls, 0);
  live = mp_mem_live_blocks();
  check(live == 0, "canli blok 0", live, 0);
  if (fails) {
    printf("layout_test FAIL checks=%ld fails=%ld live_blocks=%d\n", checks, fails, live);
    return 1;
  }
  printf("layout_test ok checks=%ld live_blocks=%d\n", checks, live);
  return 0;
}
