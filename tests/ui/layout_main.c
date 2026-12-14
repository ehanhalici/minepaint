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
 *   4. HiDPI olcegi: `Xft.dpi` ayristiricisi (ui/ui_scale.dats; kesir, bosluk/sekme, coklu satir, ilk satir olmayan,
 *      ilk `Xft.dpi` satiri karar verir, bozuk bicim, aralik sinirlari 84/299, doyma, kesik tampon) bagimsiz bir C
 *      kahiniyla (q = (tamsayi kismi + 12) / 24) her tam sayi dpi 0..400 icin; dock'un fiziksel genisligi her q icin.
 * Son satir: `layout_test ok checks=N` (hata varsa `layout_test FAIL ...`, cikis 1).
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Imlec tamsayidir: kesirli ornek nokta dikdortgenin (tamsayi kenarli) icinde kaldigi icin tabani da icindedir. */
static int px(float v) { return (int)floorf(v); }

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
int lt_probe(int mx, int my, int ph, int scroll, int n);
int lt_hit_toggle(int mx, int my, int win_w);
int lt_hit_edge(int mx, int my, int win_w);
int lt_hit_window(int mx, int my, int sh);
Rect lt_rect_collapse(float right);
Rect lt_rect_swatch(float ox, int i);
Rect lt_rect_hue(float ox, float sw);
Rect lt_rect_sv(float ox, float sw);
Rect lt_rect_track(float ox, float sw, int i);
Rect lt_rect_reset(float ox);
Rect lt_rect_tab(float ox, int t);
Rect lt_rect_row(float ox, int row);
Rect lt_rect_hex(float ox);
Rect lt_rect_toggle(float win_w);
void lt_settings_scene(int win_w, int win_h, int left, int page);
void lt_gear_scene(float gx);
Rect lt_set_rect(int part, float ox, float oy);
int lt_set_origin(int ext, int size);
int lt_set_hit(int mx, int my, int win_w, int win_h, int page);
int lt_hex_keys(const char *keys, size_t n, int which);
int lt_scale_parse(char *b, int n);
int lt_dock_px(int q);
static int hexk(const char *k, int which) { return lt_hex_keys(k, strlen(k), which); }
Rect lt_gear_rect(float gx);
int lt_hit_gear(int mx, int my, int gx);
Rect lt_rect_panel(float ox, float sw, float sh);
int lt_list_visible(int sh);
int lt_brush_count(int g);
int lt_glyph_col(int code, int col);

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
      check(lt_probe(px(mx), px(my), ph, scroll, n) == expect, what, idx, a * 10 + b);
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
  check(vis == 2, "list_visible(768) = 2 karo satiri", vis, 0);
  vis *= 4; /* 250 piksel: 4 sutun */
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
  widget(lt_rect_hex(0.0f), 9000, sh, 0, n, "ana renk hex alani", 0);
  for (i = 0; i < 8; i++) widget(lt_rect_tab(0.0f, i), 7000 + i, sh, 0, n, "sekme", i);
  /* satir 2 secili (dolgu cizilir); tum gorunen satirlar: secili olmayanlarda dolgu yok, isabet yine dogru */
  for (i = 0; i < vis; i++) {
    Rect r = lt_rect_row(0.0f, i);
    check(drawn(r), "firca karosu zemini", i, -1);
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
        check(lt_hit_window(px(p.x + p.w * (float)a / 8.0f), px(p.y + p.h * (float)b / 8.0f), sh), "tekerlek bolgesi", a, b);
  }
  /* bos alan: baslik ve panel arka plani hicbir widget'a isabet etmez */
  check(lt_probe(5, 5, sh, 0, n) == 0, "bos alan (5,5)", 0, 0);
  check(lt_probe(100, 30, sh, 0, n) == 0, "baslik", 0, 0);
  check(lt_probe(100, 548, sh, 0, n) == 0, "FIRCALAR basligi", 0, 0);
}

/* Izgara ozellikleri (tek sarma kurali, layout.dats grid_irect): n hucre, cols sutun; kok 0.
 * (a) hucre x'te [0, 250) icinde ve y'de top'tan asagida, (b) farkli iki hucre ortusmez, (c) satir-oncelikli sira:
 * i < j ise satir_i < satir_j ya da ayni satir ve x_i < x_j (ayni y <-> ayni i / cols), (d) cols'tan az hucreli
 * satir yalniz sonuncudur (satir r dolu degilse r = (n - 1) / cols). Hit/cizim uyumu: hit_vs_render. */
static void grid_props(Rect (*cell)(int), int n, int cols, float top, const char *what) {
  int i, j;
  for (i = 0; i < n; i++) {
    Rect a = cell(i);
    int r = i / cols, in_row = 0;
    check(a.x >= 0.0f && a.x + a.w <= 250.0f, what, i, 1);
    check(a.y >= top && a.w > 0.0f && a.h > 0.0f, what, i, 2);
    for (j = 0; j < n; j++) {
      Rect b = cell(j);
      if (j / cols == r) in_row++;
      if (i == j) continue;
      check(a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y, what, i, 100 + j);
    }
    for (j = i + 1; j < n; j++) {
      Rect b = cell(j);
      check(a.y < b.y || (a.y == b.y && a.x < b.x), what, i, 200 + j);
      check((a.y == b.y) == (r == j / cols), what, i, 300 + j);
    }
    check(in_row == cols || r == (n - 1) / cols, what, i, 400);
  }
}

static Rect cell_tile(int i) { return lt_rect_row(0.0f, i); }
static Rect cell_tab(int i) { return lt_rect_tab(0.0f, i); }
static Rect cell_swatch(int i) { return lt_rect_swatch(0.0f, i); }

static void grid_all(void) {
  int n;
  /* en buyuk grup 36 karo; kesilmis her n icin de (son satir dolu olmayabilir); karolar LIST_TOP (620) altinda */
  for (n = 1; n <= 36; n++) grid_props(cell_tile, n, 4, 620.0f, "karo izgarasi");
  for (n = 1; n <= 8; n++) grid_props(cell_tab, n, 4, 0.0f, "sekme izgarasi");
  for (n = 1; n <= 12; n++) grid_props(cell_swatch, n, 6, 0.0f, "renk ornegi izgarasi");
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
        check(lt_hit_toggle(px(mx), px(my), (int)ws[j]), "yuzen dugme isabeti", (int)j, a * 10 + b);
        check(lt_hit_edge(px(mx), px(my), (int)ws[j]), "dugme kenar bolgesinde (gezinme acik kalir)", (int)j, a * 10 + b);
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

/* Ayarlar penceresi: her parca cizilir (sahne) ve parcanin icindeki noktalar kendi isabet koduna duser; pencere
   orta noktada, kucuk pencerede 0'dadir; sol/sag dock ayni yerlesimi cizer. Ayar dugmesi cizilen kutusuna isabet eder. */
static void settings_vs_render(void) {
  /* parca -> isabet kodu; -1: isabet denenmez (cizgi / onizleme: paneli 1 verir). Sayfa: 0 dock, 1 arkaplan, 2 her ikisi. */
  static const int want[11] = {1, 2, 3, 4, -1, 5, 6, 7, 8, -1, 9};
  static const int on_page[11] = {2, 2, 2, 2, 2, 0, 0, 1, 1, 1, 1};
  static const int dims[3][2] = {{1000, 600}, {560, 300}, {200, 100}};
  int d, p, left, a, b, page;
  for (page = 0; page <= 1; page++)
    for (left = 0; left <= 1; left++)
      for (d = 0; d < 3; d++) {
        int ww = dims[d][0], wh = dims[d][1];
        int ox = lt_set_origin(ww, 560), oy = lt_set_origin(wh, 300);
        check(ox == (ww > 560 ? (ww - 560) / 2 : 0), "ayar kokeni x", ww, ox);
        check(oy == (wh > 300 ? (wh - 300) / 2 : 0), "ayar kokeni y", wh, oy);
        ncmd = 0;
        lt_settings_scene(ww, wh, left, page);
        check(!overflow && ncmd > 0, "ayar sahnesi cizildi", ncmd, left);
        for (p = 0; p < 11; p++) {
          Rect r = lt_set_rect(p, (float)ox, (float)oy);
          if (on_page[p] != 2 && on_page[p] != page) continue;
          check(drawn(r), "ayar parcasi cizildi", p, d);
          if (want[p] < 0) continue;
          for (a = 1; a < 6; a++)
            for (b = 1; b < 6; b++) {
              int mx = px(r.x + r.w * (float)a / 6.0f), my = px(r.y + r.h * (float)b / 6.0f);
              int got = lt_set_hit(mx, my, ww, wh, page);
              check(p == 0 ? got >= 1 : got == want[p], "ayar isabeti", p, got);
            }
        }
        check(lt_set_hit(ox - 3, oy - 3, ww, wh, page) == 0 || ox < 3 || oy < 3, "pencere disi isabet yok", ww, wh);
        check(lt_set_hit(ox + 5, oy + 5, ww, wh, page) == 1, "panelin bos kosesi 1", ww, wh);
      }
  check(lt_set_hit(10, 10, -70000, 600, 0) == -1, "gecersiz pencere genisligi reddedilir", 0, 0);
  /* Esit boyut: tum duz dugmeler (kapat, sol, sag) 80 x 24, liste satirlari 140 x 24, hex alani 24 yuksek. */
  {
    Rect c = lt_set_rect(1, 0, 0), l = lt_set_rect(5, 0, 0), r2 = lt_set_rect(6, 0, 0);
    Rect n0 = lt_set_rect(2, 0, 0), n1 = lt_set_rect(3, 0, 0), hx = lt_set_rect(10, 0, 0);
    check(c.w == 80.0f && l.w == 80.0f && r2.w == 80.0f, "dugme genislikleri esit", (int)c.w, (int)l.w);
    check(c.h == 24.0f && l.h == 24.0f && r2.h == 24.0f && n0.h == 24.0f && n1.h == 24.0f && hx.h == 24.0f,
          "dugme yukseklikleri esit", (int)c.h, (int)l.h);
    check(n0.w == n1.w, "liste satirlari esit", (int)n0.w, (int)n1.w);
  }
  {
    int gxs[3] = {256, 716, 0};
    for (a = 0; a < 3; a++) {
      Rect g = lt_gear_rect((float)gxs[a]);
      ncmd = 0;
      lt_gear_scene((float)gxs[a]);
      check(drawn(g), "ayar dugmesi cizildi", a, 0);
      for (p = 0; p <= 6; p++)
        for (b = 0; b <= 6; b++) {
          int mx = px(g.x + g.w * (float)p / 6.0f), my = px(g.y + g.h * (float)b / 6.0f);
          check(lt_hit_gear(mx, my, gxs[a]) != 0, "ayar dugmesi isabeti", a, p * 10 + b);
        }
      check(lt_hit_gear(gxs[a] - 10, 100, gxs[a]) == 0, "ayar dugmesi disi isabet yok", a, 0);
    }
  }
}

/* Hex alani klavyesi (widgets_settings_key): Enter 6 basamagi aynen, 3 basamagi #abc -> #aabbcc uygular ve
 * duzenlemeyi bitirir; baska uzunlukta uygulamaz; Esc birakir; geri silme son basamagi atar; 7. basamak, buyuk harf ve
 * onaltilik olmayan karakter yok sayilir; duzenleme bitince tuslar islenmez. */
static void hex_keys(void) {
  int bg0 = hexk("", 0);
  struct { const char *k; int bg, len, val, edit; } t[] = {
    {"ff8000\r", 0xff8000, 6, 0xff8000, 0},
    {"abc\r", 0xaabbcc, 3, 0xaabbcc, 0},
    {"12345\r", -1, 5, 0x12345, 0},
    {"1234567", -1, 6, 0x123456, 1},
    {"12\b3", -1, 2, 0x13, 1},
    {"\b", -1, 0, 0, 1},
    {"12\x1b", -1, 2, 0x12, 0},
    {"\x1b" "5", -1, 0, 0, 0},
    {"gA-9", -1, 1, 9, 1},
    {"\xc8" "7", -1, 1, 7, 1},
    {"0a0b0c\b\b\r", -1, 4, 0x0a0b, 0},
  };
  int i;
  for (i = 0; i < (int)(sizeof t / sizeof t[0]); i++) {
    int want_bg = t[i].bg < 0 ? bg0 : t[i].bg;
    check(hexk(t[i].k, 0) == want_bg, "hex alani: arkaplan", i, hexk(t[i].k, 0));
    check(hexk(t[i].k, 1) == t[i].len, "hex alani: basamak sayisi", i, hexk(t[i].k, 1));
    check(hexk(t[i].k, 2) == t[i].val, "hex alani: deger", i, hexk(t[i].k, 2));
    check(hexk(t[i].k, 3) == t[i].edit, "hex alani: duzenleme suruyor", i, hexk(t[i].k, 3));
  }
}

/* Ayristiriciya n baytlik tampon: s'nin ilk n baytı (kalan sifir). Tampon tam dolu olabilir (s >= n bayt). */
static int scale_n(const char *s, int n) {
  char b[256];
  size_t l = strlen(s);
  memset(b, 0, sizeof b);
  memcpy(b, s, l < (size_t)n ? l : (size_t)n);
  return lt_scale_parse(b, n);
}
static int scale_of(const char *s) { return scale_n(s, 256); }
#define SC_OK(q) ((q) * 10)
#define SC_MISSING 41
#define SC_RANGE 42

static void scale_parse(void) {
  struct { const char *s; int want; } t[] = {
    {"Xft.dpi:\t96", SC_OK(4)},
    {"Xft.dpi: 192", SC_OK(8)},
    {"Xft.dpi:192\n", SC_OK(8)},
    {"Xft.dpi:   \t 120 \t\n", SC_OK(5)},
    {"Xft.dpi:\t144.5", SC_OK(6)},
    {"Xft.dpi:\t131.99", SC_OK(5)},       /* 5.49.. -> 5 */
    {"Xft.dpi:\t132", SC_OK(6)},          /* tam 5.5 -> yukari 6 */
    {"Xft.dpi:\t84", SC_OK(4)},           /* 3.5 -> 4: alt sinir */
    {"Xft.dpi:\t83.999", SC_RANGE},       /* 3.49.. -> 3 */
    {"Xft.dpi:\t299.9", SC_OK(12)},       /* 12.49.. -> 12: ust sinir */
    {"Xft.dpi:\t300", SC_RANGE},          /* 12.5 -> 13 */
    {"Xft.dpi:\t960", SC_RANGE},
    {"Xft.dpi:\t0", SC_RANGE},
    {"Xft.dpi:\t0096", SC_OK(4)},
    {"Xft.dpi:\t99999999999999999999", SC_RANGE},  /* doyma: tasma yok */
    {"Xft.antialias:\t1\nXft.dpi:\t192\nXft.rgba:\trgb\n", SC_OK(8)},
    {"Xft.antialias:\t1\nXft.hinting:\t1\n", SC_MISSING},
    {"Xft.dpi:\t960\nXft.dpi:\t96\n", SC_RANGE},   /* ilk satir karar verir */
    {"Xft.dpi:\tabc\nXft.dpi:\t96\n", SC_MISSING}, /* ilk satir bozuk: ret, sonraki denenmez */
    {"*Xft.dpi:\t96\nXft.dpi:\t144\n", SC_OK(6)},
    {"", SC_MISSING},
    {"\n\n\nXft.dpi: 96", SC_OK(4)},
    {"Xft.dpi:", SC_MISSING},
    {"Xft.dpi:\t", SC_MISSING},
    {"Xft.dpi:\t96x", SC_MISSING},
    {"Xft.dpi:\t96.", SC_MISSING},
    {"Xft.dpi:\t.5", SC_MISSING},
    {"Xft.dpi:\t9 6", SC_MISSING},
    {"Xft.dpi:\t-96", SC_MISSING},
    {"Xft.dpi:\t+96", SC_MISSING},
    {"Xft.dpi:\t96\r\n", SC_MISSING},
    {" Xft.dpi:\t96", SC_MISSING},
    {"xft.dpi:\t96", SC_MISSING},
    {"Xft.dpi :\t96", SC_MISSING},
    {"Xft.dpix:\t96", SC_MISSING},
    {"Xft.dp", SC_MISSING},
  };
  char line[64];
  int i, d;
  for (i = 0; i < (int)(sizeof t / sizeof t[0]); i++)
    check(scale_of(t[i].s) == t[i].want, "olcek ayristirici: tablo", i, scale_of(t[i].s));
  /* Kahin: her tamsayi dpi (ve .5 / .99 kesirleri) icin q = (d + 12) / 24, [4, 12] disi ret. */
  for (d = 0; d <= 400; d++) {
    int q = (d + 12) / 24, want = (q >= 4 && q <= 12) ? SC_OK(q) : SC_RANGE;
    snprintf(line, sizeof line, "Xft.dpi:\t%d", d);
    check(scale_of(line) == want, "olcek ayristirici: kahin", d, scale_of(line));
    snprintf(line, sizeof line, "Xft.dpi: %d.99\n", d);
    check(scale_of(line) == want, "olcek ayristirici: kahin (kesir)", d, scale_of(line));
  }
  /* Kesik tampon: "Xft.dpi: 192" 12 bayt. Son bayt (kopyada text_seal'in NUL'u) okunmaz: NUL tam son baytta ise dizge
   * kesilmis olabilir ("Xft.dpi: 1925" de ayni tamponu verir), deger kabul EDILMEZ. n = 14'te NUL son bayttan once
   * (kabul); n <= 13'te eksik. Ikinci satira tasan tampon: satir sonu '\n' son bayttan once okunursa kabul. */
  check(scale_n("Xft.dpi: 192", 14) == SC_OK(8), "olcek ayristirici: sigan tampon", 14, scale_n("Xft.dpi: 192", 14));
  for (i = 2; i <= 13; i++)
    check(scale_n("Xft.dpi: 192", i) == SC_MISSING, "olcek ayristirici: kesik tampon", i, scale_n("Xft.dpi: 192", i));
  check(scale_n("Xft.dpi: 1925", 13) == SC_MISSING, "olcek ayristirici: kesik deger", 13, scale_n("Xft.dpi: 1925", 13));
  check(scale_n("Xft.dpi: 192\nXft.x: 1", 14) == SC_OK(8), "olcek ayristirici: kesik ikinci satir", 14,
        scale_n("Xft.dpi: 192\nXft.x: 1", 14));
  check(scale_n("Xft.dpi: 192\nXft.x: 1", 13) == SC_MISSING, "olcek ayristirici: satir sonu son baytta", 13,
        scale_n("Xft.dpi: 192\nXft.x: 1", 13));
  for (i = 4; i <= 12; i++) check(lt_dock_px(i) == 250 * i / 4, "dock fiziksel genisligi", i, lt_dock_px(i));
}

int main(void) {
#define DL(n) n();
#include "ui_dl.h"
#undef DL
  hit_vs_render();
  grid_all();
  toggle_vs_render();
  settings_vs_render();
  glyphs();
  hex_keys();
  scale_parse();
  check(cv_calls == 0, "isabet sinamasi canvas'a dokunmaz", (int)cv_calls, 0);
  if (fails) {
    printf("layout_test FAIL checks=%ld fails=%ld\n", checks, fails);
    return 1;
  }
  printf("layout_test ok checks=%ld\n", checks);
  return 0;
}
