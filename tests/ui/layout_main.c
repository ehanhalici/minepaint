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
 *   2. yazi (ui/text_art vektor parcalari): her etiketin komutlari parca cercevesine uyar (renk, ucgenler, kenar
 *      seridi: ic alfa 1 / dis alfa 0), komut sayisi tablodaki parca bloklarinin toplamidir, koseler murekkep
 *      kutusundadir; dinamik bayt kumesi (rakam, A-F, # . - _ %, nan/inf); kenar cubugunun ve ayarlar penceresinin
 *      her yazisi kendi kutusuna sigar (dugme ici, satir sonraki widget'a degmeden; deger ve hex en genis halleriyle,
 *      q = 4 ve 8).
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
void lt_label(int i, float x, float ymid);
void lt_value_scene(float v, int rgb, int n, int q);
int lt_label_n(int i);
int lt_label_piece(int i, int j, int what);
int lt_label_box(int i, int what);
int lt_glyph(int b, int what);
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
void lt_dock_copy_scene(float sx, float lx1, float ly1);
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
void lt_sv_scene(float h, float s, float v, int which);
int lt_hex_roundtrip(void);
float lt_hsv_rt(int c, int which);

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
enum { T_STATE, T_UNUSED1, T_FILL, T_FRAME, T_BEGIN, T_COLOR3, T_COLOR4, T_VERTEX, T_END, T_VERTEXC, T_TEXON, T_VERTEXT };
enum { P_QUADS, P_QSTRIP, P_FAN, P_TRIS, P_TSTRIP };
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
  /* gorunen 7 satir (slider_id.sats SLIDER_ROWS): satir 0..3 kaydirici 0..3, satir 4..6 kaydirici 5..7 (4 = PİGMENT gizli) */
  for (i = 0; i < 7; i++) {
    Rect t = lt_rect_track(0.0f, sw, i);
    int k, id = i < 4 ? i : i + 1;
    widget(t, 5000 + id, sh, 0, n, "kaydirici izi", i);
    /* basparmak dairesi (yaricap 5, iz ortasinin 2 piksel alti) her oran icin satira isabet eder */
    for (k = 0; k <= 10; k++) {
      float cx = t.x + ((float)k / 10.0f) * t.w, cy = t.y + 2.0f;
      Rect th;
      th.x = cx - 5.0f, th.y = cy - 5.0f, th.w = 10.0f, th.h = 10.0f;
      hits_inside(th, 5000 + id, sh, 0, n, "kaydirici basparmagi", i * 100 + k);
    }
  }
  {
    /* sekizinci satir bos: cizilmez ve hicbir kaydiriciya isabet etmez (PİGMENT hicbir satirda yok) */
    Rect t = lt_rect_track(0.0f, sw, 7);
    int p = lt_probe(px(t.x + t.w * 0.5f), px(t.y + 2.0f), sh, 0, n);
    check(!drawn(t), "gizli satir cizilmez", 7, -1);
    check(p < 5000 || p > 5007, "gizli satir isabetsiz", 7, p);
  }
  widget(lt_rect_reset(0.0f), 6000, sh, 0, n, "sifirla", 0);
  widget(lt_rect_hex(0.0f), 9000, sh, 0, n, "ana renk hex alani", 0);
  for (i = 0; i < 8; i++) widget(lt_rect_tab(0.0f, i), 7000 + i, sh, 0, n, "sekme", i);
  /* satir 2 secili (dolgu cizilir); tum gorunen satirlar: secili olmayanlarda dolgu yok, isabet yine dogru */
  for (i = 0; i < vis; i++) {
    Rect r = lt_rect_row(0.0f, i);
    check(drawn(r), "firca karosu zemini", i, -1);
    hits_inside(r, 8000 + i, sh, 0, n, "firca satiri", i);
    /* Kaydirma SATIR sayisidir (F7): 1 satir kaydirmada yuva i firca i + 4'e isabet eder; firca sutunu (i % 4) degismez. */
    hits_inside(r, 8000 + i + 4, sh, 1, n, "firca satiri (kaydirma 1 satir)", i);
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

/* --- Yazi: vektor parcalar (ui/text_art) --- */
/* Etiket kutulari: ozdeslik ui/text_art.list sirasidir (TEXT_LABEL_N = 30). */
#define NLABEL 30

/* Yazi kosesi: dolgu (P_TRIS icindeki T_VERTEX) ya da kenar seridi (T_VERTEXC). */
static int is_text_vtx(int k, int in_text) { return (cmds[k].tag == T_VERTEX && in_text) || cmds[k].tag == T_VERTEXC; }

/* Komut [k0, k1) araligi parca dizisi mi: her parca renk (alfa 1), ucgen basi, 3t kose, son; kontur basina serit
 * basi, cift sayida kose (ic kenar alfa 1, dis kenar alfa 0, sirayla; renk parcanin rengi), son. Parca sayisi
 * dondurulur (bozuksa -1); ucgen, kontur ve serit kosesi sayilari toplanir. */
static int pieces_ok(int k0, int k1, int *ntri, int *ncont, int *nstrip) {
  int k = k0, np = 0;
  while (k < k1) {
    float r, g, b;
    int t = 0;
    if (cmds[k].tag != T_COLOR4 || cmds[k].a != 1.0f) return -1;
    r = cmds[k].r, g = cmds[k].g, b = cmds[k].b;
    if (k + 1 >= k1 || cmds[k + 1].tag != T_BEGIN || cmds[k + 1].prim != P_TRIS) return -1;
    k += 2;
    while (k < k1 && cmds[k].tag == T_VERTEX) k++, t++;
    if (t == 0 || t % 3 != 0 || k >= k1 || cmds[k].tag != T_END) return -1;
    k++;
    *ntri += t / 3;
    do {
      int s = 0;
      if (k + 1 >= k1 || cmds[k].tag != T_BEGIN || cmds[k].prim != P_TSTRIP) return -1;
      k++;
      while (k < k1 && cmds[k].tag == T_VERTEXC) {
        if (cmds[k].a != (s % 2 ? 0.0f : 1.0f) || cmds[k].r != r || cmds[k].g != g || cmds[k].b != b) return -1;
        k++, s++;
      }
      if (s < 8 || s % 2 != 0 || k >= k1 || cmds[k].tag != T_END) return -1;
      k++;
      *ncont += 1;
      *nstrip += s;
    } while (k < k1 && cmds[k].tag == T_BEGIN);
    np++;
  }
  return np;
}

typedef struct {
  int k0, k1;           /* komut araligi */
  float x0, y0, x1, y1; /* tum kose kutusu (serit dis kenari dahil) */
  float r, g, b;
} Run;
#define MAXRUN 64
static Run runs[MAXRUN];
static int nrun;

/* Sahnedeki yazi dizileri: P_TRIS ile baslayan parca zincirleri; ardisik parcalar ayni renkteyse ayni dizidir
 * (etiket + deger gibi bitisik iki blok renkleriyle ayrilir). */
static void collect_runs(void) {
  int k = 0;
  nrun = 0;
  while (k + 1 < ncmd) {
    if (cmds[k].tag == T_COLOR4 && cmds[k + 1].tag == T_BEGIN && cmds[k + 1].prim == P_TRIS) {
      Run *ru;
      int same = nrun > 0 && runs[nrun - 1].k1 == k && runs[nrun - 1].r == cmds[k].r && runs[nrun - 1].g == cmds[k].g &&
                 runs[nrun - 1].b == cmds[k].b;
      int e = k + 2, in_tris = 1, i;
      /* parcanin sonu: son konturun END'i (ardindan kontur basi gelmez) */
      while (e < ncmd && !(cmds[e].tag == T_END && cmds[e - 1].tag == T_VERTEXC &&
                           !(e + 1 < ncmd && cmds[e + 1].tag == T_BEGIN && cmds[e + 1].prim == P_TSTRIP)))
        e++;
      e++;
      if (!same) {
        if (nrun >= MAXRUN) return;
        ru = &runs[nrun++];
        ru->k0 = k, ru->r = cmds[k].r, ru->g = cmds[k].g, ru->b = cmds[k].b;
        ru->x0 = ru->y0 = 1e9f, ru->x1 = ru->y1 = -1e9f;
      } else
        ru = &runs[nrun - 1];
      ru->k1 = e;
      for (i = k; i < e && i < ncmd; i++) {
        if (cmds[i].tag == T_END) in_tris = 0;
        if (!is_text_vtx(i, in_tris)) continue;
        if (cmds[i].x0 < ru->x0) ru->x0 = cmds[i].x0;
        if (cmds[i].y0 < ru->y0) ru->y0 = cmds[i].y0;
        if (cmds[i].x0 > ru->x1) ru->x1 = cmds[i].x0;
        if (cmds[i].y0 > ru->y1) ru->y1 = cmds[i].y0;
      }
      k = e;
    } else
      k++;
  }
}

static void run_in(int i, Rect c, const char *what, int idx) {
  Run *r = &runs[i];
  int t = 0, nc = 0, s = 0;
  check(i < nrun, what, idx, nrun);
  if (i >= nrun) return;
  check(pieces_ok(r->k0, r->k1, &t, &nc, &s) > 0, what, idx, 1);
  check(r->x0 >= c.x && r->x1 <= c.x + c.w, what, idx, (int)(r->x1 - c.x - c.w));
  check(r->y0 >= c.y && r->y1 <= c.y + c.h, what, idx, (int)(r->y1 - c.y - c.h));
}

static Rect rc(float x, float y, float w, float h) {
  Rect r;
  r.x = x, r.y = y, r.w = w, r.h = h;
  return r;
}

/* Satir yazisi kutusu: sol x (kenar seridinin yarisi icin 1 piksel pay: sol yan boslugu 0'a yakin harf, Y gibi), sag
 * sinir x1, 14 piksellik satir (ytop) +-2. */
static Rect line_box(float x, float x1, float ytop) { return rc(x - 1.0f, ytop - 2.0f, x1 - x + 1.0f, 18.0f); }

/* Ic kutu: dikdortgenin 1 piksel icerisi (cerceve cizgisine degmez). */
static Rect inner(Rect r) { return rc(r.x + 1.0f, r.y + 1.0f, r.w - 2.0f, r.h - 2.0f); }

/* Kenar cubugu (kok 0, genislik 250): her yazi kendi kutusunda. Dizi sirasi sahnenin blok sirasidir. */
static void sidebar_text_fits(const char *what) {
  int i, n = 0;
  float vx = 250.0f - 76.0f; /* slider_value_x */
  collect_runs();
  check(nrun == 1 + 1 + 14 + 2 + 8 + 1, what, nrun, 27); /* 7 gorunen kaydirici satiri (PİGMENT gizli) */
  run_in(n++, line_box(20.0f, lt_rect_collapse(250.0f).x - 4.0f, 17.0f), what, 0); /* MINEPAINT */
  run_in(n++, inner(lt_rect_collapse(250.0f)), what, 1);
  for (i = 0; i < 7; i++) {
    Rect t = lt_rect_track(0.0f, 250.0f, i);
    float ytop = t.y - 18.0f;
    run_in(n++, line_box(20.0f, vx - 4.0f, ytop), what, 10 + i);          /* etiket */
    run_in(n++, line_box(vx, 250.0f - 4.0f, ytop), what, 20 + i);         /* deger */
    check(runs[n - 1].y1 < t.y - 5.0f + 2.0f, what, 30 + i, (int)runs[n - 1].y1); /* basparmaga degmez */
  }
  run_in(n++, line_box(20.0f, lt_rect_reset(0.0f).x - 4.0f, 548.0f), what, 40); /* FIRCALAR */
  run_in(n++, inner(lt_rect_reset(0.0f)), what, 41);
  for (i = 0; i < 8; i++) run_in(n++, inner(lt_rect_tab(0.0f, i)), what, 50 + i);
  run_in(n++, inner(lt_rect_hex(0.0f)), what, 60);
}

static void texts(void) {
  int i, j, b;
  /* tablo ve komut cercevesi: her etiket parca dizisidir, parca bloklari tablodakiyle ayni, kutusu kosesini kapsar */
  for (i = 0; i < NLABEL; i++) {
    int n = lt_label_n(i), want = 0, t = 0, c = 0, s = 0, tt = 0, cc = 0, ss = 0;
    float bx0 = (float)lt_label_box(i, 0) / 16.0f, by0 = (float)lt_label_box(i, 1) / 16.0f;
    float bx1 = (float)lt_label_box(i, 2) / 16.0f, by1 = (float)lt_label_box(i, 3) / 16.0f;
    float cap = (float)lt_label_box(i, 4) / 16.0f, x = 10.0f, ym = 30.0f, base = ym + cap / 2.0f;
    check(n > 0 && n <= 16, "etiket parca sayisi", i, n);
    for (j = 0; j < n; j++) {
      int pt = lt_label_piece(i, j, 1), pc = lt_label_piece(i, j, 2), pv = lt_label_piece(i, j, 3);
      want += lt_label_piece(i, j, 0);
      tt += pt, cc += pc, ss += 2 * pv + 2 * pc;
      check(pc > 0 && pv >= 3 * pc && lt_label_piece(i, j, 0) == 3 + 3 * pt + 2 * pv + 4 * pc, "parca blogu", i, j);
    }
    check(lt_label_piece(i, n, 0) == -1, "parca indeksi sinirli", i, n);
    ncmd = 0;
    lt_label(i, x, ym);
    check(ncmd == want, "etiket komut sayisi = parca bloklari", ncmd, want);
    check(pieces_ok(0, ncmd, &t, &c, &s) == n && t == tt && c == cc && s == ss, "etiket komut cercevesi", i, t);
    collect_runs();
    check(nrun == 1, "etiket tek dizi", i, nrun);
    /* dolgu koseleri murekkep kutusunda (ic kenar: kutu icinde); serit dis kenari en cok 1 fiziksel piksel disarda */
    check(runs[0].x0 >= x + bx0 - 0.51f && runs[0].x1 <= x + bx1 + 0.51f, "etiket kutusu x", i, 0);
    check(runs[0].y0 >= base + by0 - 0.51f && runs[0].y1 <= base + by1 + 0.51f, "etiket kutusu y", i, 0);
    check(cap > 0.0f && by0 < 0.0f, "buyuk harf yuksekligi", i, (int)cap);
  }
  check(lt_label_n(NLABEL) == -1 && lt_label_n(-1) == -1, "etiket kimligi sinirli", 0, 0);
  ncmd = 0;
  lt_label(NLABEL, 0.0f, 0.0f);
  check(ncmd == 0, "gecersiz etiket cizilmez", ncmd, 0);
  /* bayt -> glif: yalniz dinamik kume; kucuk n a i f buyuge katlanir (nan / inf), digerleri glifsiz */
  for (b = -1; b < 257; b++) {
    const char *set = "0123456789ABCDEF#.-_%NI";
    int in = b > 0 && b < 256 && strchr(set, b) != NULL;
    int lower = b == 'n' || b == 'a' || b == 'i' || b == 'f';
    check((lt_glyph(b, 0) >= 0) == (in || lower), "glif kumesi", b, lt_glyph(b, 0));
    if (lower) check(lt_glyph(b, 1) == lt_glyph(b - 32, 1) && lt_glyph(b, 0) == lt_glyph(b - 32, 0), "kucuk harf katlanir", b, 0);
  }
  check(lt_glyph('0', 0) == lt_glyph('9', 0), "rakamlar esit genislik", lt_glyph('0', 0), lt_glyph('9', 0));
  /* kenar cubugu: varsayilan durum (q = 4) ve dinamik metnin en genis halleri (kaydirici araliklarinin uclari, hex) */
  ncmd = 0;
  lt_scene(0.0f, 250.0f, 768, 3, 0, 0, 2);
  sidebar_text_fits("yazi kutusunda (varsayilan)");
  {
    static const float vs[] = {-2.0f, 25.0f, -1.875f, 10.0f, 0.0f, 8.88f};
    static const int rgbs[] = {0xdddddd, 0x000000, 0xffffff, 0x8b4ab0};
    size_t a, c;
    for (a = 0; a < sizeof vs / sizeof vs[0]; a++)
      for (c = 0; c < sizeof rgbs / sizeof rgbs[0]; c++) {
        ncmd = 0;
        lt_value_scene(vs[a], rgbs[c], -1, 4);
        sidebar_text_fits("yazi kutusunda (deger / hex)");
      }
    for (j = 0; j <= 6; j++) {
      ncmd = 0;
      lt_value_scene(-2.0f, 0xddddd, j, 4);
      sidebar_text_fits("yazi kutusunda (hex duzenleme)");
    }
  }
  /* serit genisligi: q = 8'de yari genislik yarilanir (1 fiziksel piksel); kutu yine sigar */
  ncmd = 0;
  lt_value_scene(25.0f, 0xdddddd, -1, 8);
  sidebar_text_fits("yazi kutusunda (q = 8)");
  /* ayarlar: sayfa 0 / 1, sol / sag dock, q = 4 ve 8 */
  {
    int page, left;
    for (page = 0; page < 4; page++)
      for (left = 0; left <= 1; left++) {
        int ox = lt_set_origin(1000, 560), oy = lt_set_origin(600, 300), n = 0, p1 = page % 2;
        Rect cl = lt_set_rect(1, (float)ox, (float)oy), hx = lt_set_rect(10, (float)ox, (float)oy);
        Rect pl = lt_set_rect(0, (float)ox, (float)oy);
        ncmd = 0;
        lt_settings_scene(1000, 600, left, page);
        collect_runs();
        check(nrun == 7, "ayar yazilari", page, nrun);
        run_in(n++, line_box((float)ox + 20.0f, cl.x - 4.0f, (float)oy + 17.0f), "AYARLAR", page);
        run_in(n++, inner(cl), "KAPAT", page);
        run_in(n++, inner(lt_set_rect(2, (float)ox, (float)oy)), "PANEL", page);
        run_in(n++, inner(lt_set_rect(3, (float)ox, (float)oy)), "ARKA PLAN", page);
        if (!p1) {
          run_in(n++, line_box((float)ox + 184.0f, lt_set_rect(5, (float)ox, (float)oy).x - 4.0f, (float)oy + 68.0f),
                 "PANEL KONUMU", page);
          run_in(n++, inner(lt_set_rect(5, (float)ox, (float)oy)), "SOL", page);
          run_in(n++, inner(lt_set_rect(6, (float)ox, (float)oy)), "SAG", page);
        } else {
          run_in(n++, line_box((float)ox + 184.0f, pl.x + pl.w - 16.0f, (float)oy + 68.0f), "ARKA PLAN RENGI", page);
          run_in(n++, inner(hx), "hex", page);
          run_in(n++, line_box(hx.x + hx.w + 4.0f, pl.x + pl.w - 16.0f, (float)oy + 225.0f), "ELLE DEGISTIR", page);
        }
      }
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

/* Ayarlar penceresi parcalari ve izgaralari (layout.dats set_irect, set_nav_irect, set_side_irect; grid_irect), her
 * pencere boyutunda (panelden kucuk: kok 0) ve iki sayfada: (a) her parca panel [ox, ox + 560) x [oy, oy + 300)
 * icinde, (b) ayni sayfanin farkli iki parcasi (panel haric) ortusmez, (c) kategori listesi 1 sutun (hucre i:
 * x 16, y 56 + 28 i, 140 x 24), dock konumu 2 sutun (hucre i: x 366 + 90 i, y 64, 80 x 24), satir-oncelikli sira,
 * (d) hucre merkezindeki isabet hucrenin kodu: liste her iki sayfada, dock konumu yalniz dock sayfasinda (arkaplan
 * sayfasinda o nokta yalniz panel). Parca kodlari lt_set_rect, isabet kodlari lt_set_hit ile aynidir. */
static void settings_cells(void) {
  /* parca -> sayfa (0 dock, 1 arkaplan, 2 her ikisi); 0 panel ayrica. */
  static const int on_page[11] = {2, 2, 2, 2, 2, 0, 0, 1, 1, 1, 1};
  static const int dims[][2] = {{1000, 600}, {560, 300}, {561, 301}, {559, 299}, {200, 100}, {0, 0}, {1, 1},
                                {3840, 2160}, {65535, 65535}};
  int d, page, p, q, i;
  for (d = 0; d < (int)(sizeof dims / sizeof dims[0]); d++)
    for (page = 0; page <= 1; page++) {
      int ww = dims[d][0], wh = dims[d][1];
      int ox = lt_set_origin(ww, 560), oy = lt_set_origin(wh, 300);
      for (p = 1; p < 11; p++) {
        Rect a = lt_set_rect(p, (float)ox, (float)oy);
        if (on_page[p] != 2 && on_page[p] != page) continue;
        check(a.x >= (float)ox && a.y >= (float)oy && a.x + a.w <= (float)(ox + 560) && a.y + a.h <= (float)(oy + 300) &&
                  a.w > 0.0f && a.h > 0.0f,
              "ayar parcasi panel icinde", p, d);
        for (q = p + 1; q < 11; q++) {
          Rect b = lt_set_rect(q, (float)ox, (float)oy);
          if (on_page[q] != 2 && on_page[q] != page) continue;
          check(a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y, "ayar parcalari ortusmez",
                p, q);
        }
      }
      for (i = 0; i < 2; i++) {
        Rect n = lt_set_rect(2 + i, (float)ox, (float)oy), s = lt_set_rect(5 + i, (float)ox, (float)oy);
        Rect n0 = lt_set_rect(2, (float)ox, (float)oy), s0 = lt_set_rect(5, (float)ox, (float)oy);
        check(n.x == (float)(ox + 16) && n.y == (float)(oy + 56 + 28 * i) && n.w == 140.0f && n.h == 24.0f,
              "kategori listesi hucresi (1 sutun, adim 28)", i, d);
        check(s.x == (float)(ox + 366 + 90 * i) && s.y == (float)(oy + 64) && s.w == 80.0f && s.h == 24.0f,
              "dock konumu hucresi (2 sutun, adim 90)", i, d);
        check(i == 0 || (n.y > n0.y && n.x == n0.x), "kategori listesi satir-oncelikli", i, d);
        check(i == 0 || (s.y == s0.y && s.x > s0.x), "dock konumu satir-oncelikli", i, d);
        check(lt_set_hit(px(n.x + n.w * 0.5f), px(n.y + n.h * 0.5f), ww, wh, page) == 3 + i, "kategori hucresi merkezi",
              i, page);
        check(lt_set_hit(px(s.x + s.w * 0.5f), px(s.y + s.h * 0.5f), ww, wh, page) == (page == 0 ? 5 + i : 1),
              "dock konumu hucresi merkezi", i, page);
      }
    }
}

/* Hex alani klavyesi (widgets_settings_key): Enter 6 basamagi aynen, 3 basamagi #abc -> #aabbcc uygular ve
 * duzenlemeyi bitirir; baska uzunlukta uygulamaz; Esc birakir; geri silme son basamagi atar; 7. basamak, buyuk harf ve
 * onaltilik olmayan karakter yok sayilir; duzenleme bitince tuslar islenmez. */
/* --- F2: SV kutusunun ekrandaki rengi = secilen HSV rengi (yazilim tarayicisi) ---
 * Sahnenin SV kutusu icin verdigi GL_QUADS ilkelleri (koseleri SV dikdortgeninin icinde) yazilimda taranir: her dortgen
 * iki ucgene bolunur (GL'nin yaptigi gibi; iki kosegen secenegi de denenir), renk ve alfa agirlik merkezi koordinatiyla
 * aradegerlenir, GL_SRC_ALPHA / 1 - SRC_ALPHA ile karistirilir ve her ilkelden sonra 8 bite yuvarlanir (RGB8 cerceve
 * tamponu). Her piksel merkezindeki sonuc, o merkezin (s, v) degerinin HSV -> RGB'si (cift duyarlikli bagimsiz basvuru)
 * ile karsilastirilir. Ozellik: kanal basina |fark| <= SV_TOL / 255 (iki 8-bit yuvarlama). Tek dortgenli eski cizim
 * (beyaz, saf ton, siyah, siyah koseler) bunu bozar: ucgen bolunmesi s ve v'de ikidogrusal olmayan renk verir. */
#define SV_TOL 1.0
static double ref_ch(double h, double s, double v, int ch) {
  /* hsv -> rgb, h in [0, 1): kanal ch (0 r, 1 g, 2 b) */
  double hh = h * 6.0, f, p, q, t, r, g, b;
  int i = (int)hh;
  if (i >= 6) i = 0;
  f = hh - (double)i;
  p = v * (1.0 - s), q = v * (1.0 - s * f), t = v * (1.0 - s * (1.0 - f));
  switch (i) {
  case 0: r = v, g = t, b = p; break;
  case 1: r = q, g = v, b = p; break;
  case 2: r = p, g = v, b = t; break;
  case 3: r = p, g = q, b = v; break;
  case 4: r = t, g = p, b = v; break;
  default: r = v, g = p, b = q; break;
  }
  return ch == 0 ? r : ch == 1 ? g : b;
}
static double fb8[256 * 128][3];
typedef struct { float x, y, c[4]; } SvV;
static int in_rect(Rect r, float x, float y) { return x >= r.x && x <= r.x + r.w && y >= r.y && y <= r.y + r.h; }
static double edgef(const SvV *a, const SvV *b, double x, double y) {
  return ((double)b->x - a->x) * (y - a->y) - ((double)b->y - a->y) * (x - a->x);
}
static void sv_tri(Rect r, int W, int H, const SvV *a, const SvV *b, const SvV *c, double out[][4], unsigned char *hit) {
  double area = edgef(a, b, c->x, c->y);
  int px, py, k;
  if (area == 0.0) return;
  for (py = 0; py < H; py++)
    for (px = 0; px < W; px++) {
      double x = r.x + px + 0.5, y = r.y + py + 0.5;
      double w0 = edgef(b, c, x, y) / area, w1 = edgef(c, a, x, y) / area, w2 = edgef(a, b, x, y) / area;
      if (w0 < -1e-9 || w1 < -1e-9 || w2 < -1e-9) continue;
      if (hit[py * W + px]) continue; /* ortak kenar: piksel bir kez (GL'nin sol-ust kurali) */
      hit[py * W + px] = 1;
      for (k = 0; k < 4; k++) out[py * W + px][k] = w0 * a->c[k] + w1 * b->c[k] + w2 * c->c[k];
    }
}
/* cmds[i0..]: SV dikdortgeni icindeki dortgen ilkellerini tarar; diag: 0 (0,1,2)+(0,2,3), 1 (0,1,3)+(1,2,3). Doner:
 * en buyuk kanal farki (255 olcegi); ilkel sayisi *nq. */
static double sv_raster(Rect r, float h, int diag, int *nq) {
  static double src[256 * 128][4];
  static unsigned char hit[256 * 128];
  int W = (int)r.w, H = (int)r.h, i, px, py, k;
  float cur[4] = {1, 1, 1, 1};
  double worst = 0.0;
  SvV q[4];
  int nv = -1;
  *nq = 0;
  for (i = 0; i < W * H; i++) fb8[i][0] = fb8[i][1] = fb8[i][2] = 0.5;
  for (i = 0; i < ncmd; i++) {
    Cmd *c = &cmds[i];
    if (c->tag == T_BEGIN) nv = c->prim == P_QUADS ? 0 : -1;
    else if (c->tag == T_COLOR3) cur[0] = c->r, cur[1] = c->g, cur[2] = c->b, cur[3] = 1.0f;
    else if (c->tag == T_COLOR4) cur[0] = c->r, cur[1] = c->g, cur[2] = c->b, cur[3] = c->a;
    else if (c->tag == T_VERTEX && nv >= 0 && nv < 4) {
      q[nv].x = c->x0, q[nv].y = c->y0;
      for (k = 0; k < 4; k++) q[nv].c[k] = cur[k];
      if (++nv == 4) {
        int all = 1;
        for (k = 0; k < 4; k++) all &= in_rect(r, q[k].x, q[k].y);
        nv = 0;
        if (!all) continue;
        ++*nq;
        memset(hit, 0, sizeof hit);
        for (k = 0; k < W * H; k++) src[k][3] = -1.0;
        if (diag == 0) sv_tri(r, W, H, &q[0], &q[1], &q[2], src, hit), sv_tri(r, W, H, &q[0], &q[2], &q[3], src, hit);
        else sv_tri(r, W, H, &q[0], &q[1], &q[3], src, hit), sv_tri(r, W, H, &q[1], &q[2], &q[3], src, hit);
        for (k = 0; k < W * H; k++) {
          int ch;
          if (src[k][3] < 0.0) continue;
          for (ch = 0; ch < 3; ch++) {
            double v = src[k][ch] * src[k][3] + fb8[k][ch] * (1.0 - src[k][3]);
            fb8[k][ch] = floor(v * 255.0 + 0.5) / 255.0;
          }
        }
      }
    } else if (c->tag == T_END) nv = -1;
  }
  for (py = 0; py < H; py++)
    for (px = 0; px < W; px++) {
      double s = (px + 0.5) / r.w, v = 1.0 - (py + 0.5) / r.h;
      for (k = 0; k < 3; k++) {
        double d = fabs(fb8[py * W + px][k] - ref_ch(h, s, v, k)) * 255.0;
        if (d > worst) worst = d;
      }
    }
  return worst;
}
static void sv_colour(void) {
  static const float hs[] = {0.0f, 0.1f, 1.0f / 6.0f, 0.25f, 0.5f, 0.6f, 0.83f, 0.97f};
  int a, which, diag, nq;
  double worst_all = 0.0;
  for (which = 0; which <= 1; which++)
    for (a = 0; a < (int)(sizeof hs / sizeof hs[0]); a++) {
      Rect r = which == 0 ? lt_rect_sv(0.0f, 250.0f) : lt_set_rect(8, (float)lt_set_origin(1000, 560), (float)lt_set_origin(600, 300));
      ncmd = 0;
      lt_sv_scene(hs[a], 0.3f, 0.6f, which);
      for (diag = 0; diag <= 1; diag++) {
        double w = sv_raster(r, hs[a], diag, &nq);
        check(nq >= 1, "SV kutusu dortgenle cizildi", which, a);
        check(w <= SV_TOL, "SV pikseli = HSV(merkez) (F2)", which, a * 10 + diag);
        if (w > worst_all) worst_all = w;
      }
    }
  printf("sv_colour: en buyuk kanal farki %.3f / 255 (sinir %.1f)\n", worst_all, SV_TOL);
}

/* F3: gosterilen metin = scene.dats hex_print'in duzenlenmeyen bicimi "#%06X" (G18f: bicim sabit dizge). */
int lt_hex_char(int v, int i) {
  static int last = -1;
  static char b[16];
  if (v != last) snprintf(b, sizeof b, "#%06X", (unsigned)v), last = v;
  return (unsigned char)b[1 + i];
}
static void hex_roundtrip(void) {
  int bad = lt_hex_roundtrip();
  check(bad == 0, "hex: gosterilen #%06X geri yazilinca ayni renk (2^24 deger, F3)", bad, 0);
}

/* HSV <-> RGB: 2^24 bayt rengin hepsinde rgb -> hsv -> rgb kanal farki <= HSV_TOL (2^-20) ve ton [0, 1) (F9). */
#define HSV_TOL 0x1p-20f /* 2^-20 ~ 9.5e-7: 1 yakininda 8 ulp; olculen en buyuk 7.75e-7 */
static void hsv_roundtrip(void) {
  int c, bad = 0, badh = 0;
  float worst = 0.0f;
  for (c = 0; c < 16777216; c++) {
    float e = lt_hsv_rt(c, 0), h = lt_hsv_rt(c, 1);
    if (!(e <= HSV_TOL)) bad++;
    if (e > worst) worst = e;
    if (!(h >= 0.0f && h < 1.0f)) badh++;
  }
  check(bad == 0, "hsv <-> rgb gidis-donus farki", bad, (int)(worst * 1e9f));
  check(badh == 0, "rgb -> hsv tonu [0, 1)", badh, 0);
  fprintf(stderr, "hsv_roundtrip: en buyuk fark %.3g\n", (double)worst);
}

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
    {"gA-9", -1, 2, 0xa9, 1}, /* F3: buyuk A-F de basamak (gosterilen "#%06X" geri yazilabilir) */
    {"Ff\r", -1, 2, 0xff, 0},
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

/* Dock kopyasi (DockReuse): beyaz renk, doku acik, tek dortgen [sx, lx1) x [0, ly1) (ust kenar t = 1: doku satiri 0
 * pencerenin alt satiri), son, 2B durum (doku kapanir). Baska komut yok. */
static void dock_copy(void) {
  static const float c[3][3] = {{0.0f, 250.0f, 600.0f}, {750.0f, 1000.0f, 900.0f}, {562.5f, 1125.0f, 450.0f}};
  static const float st[4][4] = {{0, 0, 0, 1}, {1, 0, 1, 1}, {1, 1, 1, 0}, {0, 1, 0, 0}};
  int a, k;
  for (a = 0; a < 3; a++) {
    ncmd = 0;
    lt_dock_copy_scene(c[a][0], c[a][1], c[a][2]);
    check(ncmd == 9, "dock kopyasi 9 komut", a, ncmd);
    if (ncmd != 9) continue;
    check(cmds[0].tag == T_COLOR4 && cmds[0].r == 1.0f && cmds[0].g == 1.0f && cmds[0].b == 1.0f && cmds[0].a == 1.0f,
          "dock kopyasi beyaz", a, 0);
    check(cmds[1].tag == T_TEXON, "dock kopyasi doku acik", a, 1);
    check(cmds[2].tag == T_BEGIN && cmds[2].prim == P_QUADS, "dock kopyasi dortgen", a, 2);
    for (k = 0; k < 4; k++) {
      Cmd *v = &cmds[3 + k];
      float x = st[k][0] ? c[a][1] : c[a][0], y = st[k][1] ? c[a][2] : 0.0f;
      check(v->tag == T_VERTEXT && v->x0 == x && v->y0 == y && v->r == st[k][2] && v->g == st[k][3],
            "dock kopyasi kosesi", a, k);
    }
    check(cmds[7].tag == T_END, "dock kopyasi son", a, 7);
    check(cmds[8].tag == T_STATE, "dock kopyasi 2B durum (doku kapali)", a, 8);
  }
}

int main(void) {
#define DL(n) n();
#include "ui_dl.h"
#undef DL
  hit_vs_render();
  grid_all();
  toggle_vs_render();
  settings_vs_render();
  settings_cells();
  dock_copy();
  texts();
  hex_keys();
  hex_roundtrip();
  hsv_roundtrip();
  sv_colour();
  scale_parse();
  check(cv_calls == 0, "isabet sinamasi canvas'a dokunmaz", (int)cv_calls, 0);
  if (fails) {
    printf("layout_test FAIL checks=%ld fails=%ld\n", checks, fails);
    return 1;
  }
  printf("layout_test ok checks=%ld\n", checks);
  return 0;
}
