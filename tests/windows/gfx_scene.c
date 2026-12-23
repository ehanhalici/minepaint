/* tests/windows/gfx_scene.c: uc arka ucun ORTAK sahnesi. Ayni komut dizisi, ayni sayilar; arka uca gore dal yoktur.
 * Kareler: dab'lar (yumusak, sert, silgi, dondurulmus, elips, tile kenarinda), tile birlestirme (zoom 0.25 .. 8), geri al /
 * yinele (dort atlas), arayuz komutlarinin hepsi, dock yedegi, boyutlandirma. Karsilastirma: tests/windows/gfx_diff.py. */
#include "gfx_scene.h"

#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { STATE2D, FILL, FRAME, BEGIN, COLOR3, COLOR4, VERTEX, VERTEXC, END, TEXON, VERTEXT };
enum { QUADS, QUAD_STRIP, FAN, TRIANGLES, TRI_STRIP };
#define NT 9 /* tile i: (i % 3 - 1, i / 3 - 1) */

static const char *g_dir;
static int g_w, g_h, g_n;
static unsigned char g_px[1024 * 1024 * 3];

static int g_bad;
static void claim(int ok, const char *what) {
  if (!ok) { g_bad++; fprintf(stderr, "FAIL sahne: %s\n", what); }
}

static uint32_t rng = 20241;
static uint32_t rnd(void) { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
static float rf(float lo, float hi) { return lo + (hi - lo) * (float)(rnd() % 100000) / 100000.0f; }

static void fit(Gfx *g, int w, int h) { g_w = w; g_h = h; sf_fit(g, w, h); }

static void snap(Gfx *g, const char *name) {
  char path[512];
  int head[2] = {g_w, g_h};
  sf_read(g, g_w, g_h, g_px);
  snprintf(path, sizeof path, "%s/%02d_%s.rgb", g_dir, g_n++, name);
  FILE *f = fopen(path, "wb");
  if (!f) { fprintf(stderr, "yazilamadi: %s\n", path); exit(2); }
  fwrite(head, sizeof head, 1, f);
  fwrite(g_px, 1, (size_t)g_w * (size_t)g_h * 3, f);
  fclose(f);
  sf_present(g);
}

static void dab(Gfx *g, int erase, float x, float y, float r, float cr, float cg, float cb, float opq, float hard, float aspect, float angle) {
  for (int t = 0; t < NT; t++) gs_dab(g, t, t % 3 - 1, t / 3 - 1, erase, x, y, r, cr, cg, cb, opq, hard, aspect, angle);
}

/* tuval butun pencerede; arayuz gecisi bos (kare sirasi: tuval, arayuz, sunma) */
static void canvas(Gfx *g, float cx, float cy, float zoom, float bg) {
  gs_canvas(g, NT, 0, g_w, g_h, cx, cy, zoom, bg, bg, bg * 0.5f);
  gs_ui_begin(g, g_w, g_h, 1);
  gs_cmd(g, STATE2D, 0, 0, 0, 0, 0, 0, 0, 0, 0);
}

static void dabs(Gfx *g) {
  dab(g, 0, 90, 80, 60, 1, 0.2f, 0, 1, 0, 1, 0);          /* yumusak */
  canvas(g, 0, 0, 1, 0.9f); snap(g, "soft");
  dab(g, 0, 250, 90, 55, 0, 0.4f, 1, 0.8f, 0.9f, 1, 0);   /* sert */
  dab(g, 0, 400, 90, 40, 0.1f, 0.7f, 0.2f, 1, 1, 1, 0);
  canvas(g, 0, 0, 1, 0.9f); snap(g, "hard");
  dab(g, 0, 120, 250, 70, 0.6f, 0, 0.6f, 0.9f, 0.5f, 3, 30);  /* elips, dondurulmus */
  dab(g, 0, 320, 260, 80, 0.9f, 0.6f, 0, 0.7f, 0.7f, 5.5f, 217);
  dab(g, 0, 500, 260, 50, 0, 0, 0, 0.5f, 0.3f, 1.7f, -75);
  canvas(g, 0, 0, 1, 0.9f); snap(g, "ellipse");
  dab(g, 1, 110, 100, 40, 0, 0, 0, 1, 0.4f, 1, 0);        /* silgi */
  dab(g, 1, 330, 250, 60, 0, 0, 0, 0.6f, 0.8f, 2, 60);
  canvas(g, 0, 0, 1, 0.9f); snap(g, "eraser");
  for (int i = 0; i < 12; i++) dab(g, 0, 3, -20 + 25 * (float)i, 1 + 2.5f * (float)i, 0.1f * (float)i, 0.5f, 1, 0.7f, 0.5f, 1, 0);
  dab(g, 0, 0, 0, 120, 0.3f, 0.1f, 0.9f, 0.5f, 0.6f, 1.4f, 10); /* dort tile'in kosesi */
  canvas(g, 300, 200, 1, 0.9f); snap(g, "edges");
  for (int i = 0; i < 300; i++)
    dab(g, i % 7 == 0, rf(-280, 340), rf(-190, 280), rf(0.4f, 30), rf(0, 1), rf(0, 1), rf(0, 1), rf(0.05f, 1), rf(0, 1), rf(1, 8), rf(-359, 359));
  canvas(g, 300, 200, 1, 0.9f); snap(g, "random");
  for (int i = 0; i < 400; i++)                              /* ayni yere ince birikim (dusuk opaklik) */
    dab(g, 0, 100 + 40 * sinf((float)i * 0.05f), -300 + 0.7f * (float)i, 14, 0.8f, 0.3f, 0.1f, 0.04f, 0.2f, 1, 0);
  canvas(g, 300, 320, 1, 1); snap(g, "stroke");
}

static void zooms(Gfx *g) {
  static const float z[] = {0.25f, 0.33f, 0.5f, 0.75f, 1, 1.15f, 1.5f, 2, 3.7f, 8};
  static const char *const name[] = {"zoom025", "zoom033", "zoom05", "zoom075", "zoom1sub", "zoom115", "zoom15", "zoom2", "zoom37", "zoom8"};
  for (int i = 0; i < 10; i++) {
    canvas(g, 311.3f - 20 * z[i], 207.6f + 10 * z[i], z[i], 0.5f);
    snap(g, name[i]);
  }
}

/* Kaydet, ustunu boya, geri al, yinele: geri alinan kare ilkiyle, yinelenen boyanmisla BIT BIT aynidir. Bloklar iki tile'da ve
 * dort atlasin dordundedir; dab'lar bloklarin icinde kalir (silginin yaricapi buyutulur: canvas/dab_pure.dats mode_radius). */
static void undo_patches(Gfx *g, Undo *u, int swap) {
  static const int slot[4] = {5, 4096 + 63, 8192 + 64 * 63 + 7, 16383};
  for (int i = 0; i < 4; i++) gs_patch(g, u, swap, slot[i], 1 + 3 * (i / 2), 1 + i, i < 2 ? 2 : 15);
}

static void undo(Gfx *g) {
  static unsigned char before[600 * 400 * 3], after[600 * 400 * 3];
  Undo *u = gs_undo_new();
  canvas(g, 100, 300, 1, 0.2f); snap(g, "undo_a");
  memcpy(before, g_px, sizeof before);
  undo_patches(g, u, 0);
  for (int i = 0; i < 4; i++) dab(g, i == 3, 96 + 64 * (float)i, i < 2 ? -160 : 32, i == 3 ? 8 : 30, 1, 0, 0.5f, 1, 0.7f, 1, 0);
  canvas(g, 100, 300, 1, 0.2f); snap(g, "undo_b");
  memcpy(after, g_px, sizeof after);
  claim(memcmp(before, after, sizeof before) != 0, "geri alinacak dab gorunur");
  undo_patches(g, u, 1);
  canvas(g, 100, 300, 1, 0.2f); snap(g, "undo_c");
  claim(memcmp(before, g_px, sizeof before) == 0, "geri alinan kare ilkiyle bit bit ayni");
  undo_patches(g, u, 1);
  canvas(g, 100, 300, 1, 0.2f); snap(g, "undo_d");
  claim(memcmp(after, g_px, sizeof after) == 0, "yinelenen kare boyanmisla bit bit ayni");
  gs_undo_free(u);
}

static void shapes(Gfx *g, float off) {
  gs_cmd(g, STATE2D, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, FILL, 0, 10 + off, 10, 90, 60 + off, 0.2f, 0.3f, 0.8f, 1);
  gs_cmd(g, FILL, 0, 60, 30 + off, 140 + off, 80, 0.9f, 0.3f, 0.1f, 0.5f);
  gs_cmd(g, FILL, 0, 150, 20, 150.4f, 60, 1, 1, 1, 1);           /* bir pikselden ince */
  gs_cmd(g, FRAME, 0, 160 + off, 10, 230, 60 + off, 1, 1, 0, 1);
  gs_cmd(g, FRAME, 0, 170, 20 + off, 220 + off, 50, 0, 1, 1, 0.5f);
  gs_cmd(g, FRAME, 0, 235, 10, 236, 40, 1, 1, 1, 1);
  gs_cmd(g, BEGIN, QUADS, 0, 0, 0, 0, 0, 0, 0, 0);
  for (int q = 0; q < 2; q++) {
    float x = 250 + 60 * (float)q;
    gs_cmd(g, VERTEXC, 0, x, 12, 0, 0, 1, 0, 0, 1);
    gs_cmd(g, VERTEXC, 0, x + 50, 12 + off, 0, 0, 0, 1, 0, 1);
    gs_cmd(g, VERTEXC, 0, x + 45, 70, 0, 0, 0, 0, 1, 0.5f);
    gs_cmd(g, VERTEXC, 0, x + 5 + off, 65, 0, 0, 1, 1, 1, 0.2f);
  }
  gs_cmd(g, END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, BEGIN, QUAD_STRIP, 0, 0, 0, 0, 0, 0, 0, 0);
  for (int i = 0; i <= 12; i++) {
    float a = (float)i * 0.4f, c = (float)i / 12;
    gs_cmd(g, COLOR4, 0, 0, 0, 0, 0, c, 1 - c, 0.5f, 0.8f);
    gs_cmd(g, VERTEX, 0, 80 + 50 * cosf(a) + off, 150 + 50 * sinf(a), 0, 0, 0, 0, 0, 0);
    gs_cmd(g, VERTEX, 0, 80 + 30 * cosf(a), 150 + 30 * sinf(a), 0, 0, 0, 0, 0, 0);
  }
  gs_cmd(g, END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, BEGIN, FAN, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, COLOR3, 0, 0, 0, 0, 0, 0.9f, 0.9f, 0.2f, 0);
  gs_cmd(g, VERTEX, 0, 220 + off, 150, 0, 0, 0, 0, 0, 0);
  for (int i = 0; i <= 40; i++) {
    float a = 6.2831853f * (float)i / 40;
    if (i % 10 == 0) gs_cmd(g, COLOR4, 0, 0, 0, 0, 0, 0.2f, 0.02f * (float)i, 1, 0.6f);
    gs_cmd(g, VERTEX, 0, 220 + off + 45 * cosf(a), 150 + 45 * sinf(a), 0, 0, 0, 0, 0, 0);
  }
  gs_cmd(g, END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, BEGIN, TRIANGLES, 0, 0, 0, 0, 0, 0, 0, 0);
  for (int i = 0; i < 9; i++)
    gs_cmd(g, VERTEXC, 0, 290 + 22 * (float)(i % 5) + off, 110 + 33 * (float)((i * 2) % 3), 0, 0, 0.3f * (float)(i % 3), 0.4f, 0.8f, 0.7f);
  gs_cmd(g, END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, BEGIN, TRI_STRIP, 0, 0, 0, 0, 0, 0, 0, 0);          /* yazi kenari gibi: alfa 1 -> 0 */
  for (int i = 0; i < 24; i++)
    gs_cmd(g, VERTEXC, 0, 20 + 15 * (float)(i / 2) + off, 220 + 3 * sinf((float)i) + (i & 1 ? 1.2f : 0), 0, 0, 1, 1, 1, i & 1 ? 0.0f : 1.0f);
  gs_cmd(g, END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
}

static void ui(Gfx *g) {
  static const float s[] = {1, 1.25f, 1.5f};
  static const char *const name[] = {"ui1", "ui125", "ui15", "ui1sub", "ui125sub", "ui15sub"};
  for (int i = 0; i < 6; i++) {
    gs_canvas(g, NT, 100, g_w - 100, g_h, 50, 60, 0.6f, 0.15f, 0.2f, 0.3f);
    gs_ui_begin(g, g_w, g_h, s[i % 3]);
    shapes(g, i < 3 ? 0.0f : 0.37f);
    snap(g, name[i]);
  }
  /* cok uzun ilkel: dizi birden cok kez bosalir */
  gs_canvas(g, 0, 0, g_w, g_h, 0, 0, 1, 0, 0, 0);
  gs_ui_begin(g, g_w, g_h, 1);
  gs_cmd(g, STATE2D, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, BEGIN, FAN, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, VERTEXC, 0, 300, 200, 0, 0, 1, 1, 1, 0.5f);
  for (int i = 0; i <= 3000; i++) {
    float a = 6.2831853f * (float)i / 3000;
    gs_cmd(g, VERTEXC, 0, 300 + 190 * cosf(a), 200 + 190 * sinf(a), 0, 0, 0.5f + 0.5f * cosf(a), 0.3f, 0.6f, 0.5f);
  }
  gs_cmd(g, END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  for (int i = 0; i < 700; i++)
    gs_cmd(g, FILL, 0, (float)(i % 40) * 15, (float)(i / 40) * 20, (float)(i % 40) * 15 + 7, (float)(i / 40) * 20 + 9, 0.2f, 0.9f, 0.1f, 0.4f);
  snap(g, "ui_long");
}

/* Yedekten cizilen dortgen: dock_copy sahnesinin yaptigi (ui/scene.sats scene_dock_copy_begin). */
static void dock_quad(Gfx *g, float x0, float x1, float h) {
  gs_cmd(g, STATE2D, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, TEXON, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, BEGIN, QUADS, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, COLOR4, 0, 0, 0, 0, 0, 1, 1, 1, 1);
  gs_cmd(g, VERTEXT, 0, x0, 0, 0, 0, 0, 1, 0, 0);
  gs_cmd(g, VERTEXT, 0, x1, 0, 0, 0, 1, 1, 0, 0);
  gs_cmd(g, VERTEXT, 0, x1, h, 0, 0, 1, 0, 0, 0);
  gs_cmd(g, VERTEXT, 0, x0, h, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, END, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, STATE2D, 0, 0, 0, 0, 0, 0, 0, 0, 0);
}

static void dock(Gfx *g) {
  static unsigned char first[600 * 400 * 3];
  /* sagda: cizilir, yedeklenir; sonraki kare yalniz yedekten */
  gs_canvas(g, NT, 0, g_w - 180, g_h, 50, 60, 1, 0.15f, 0.2f, 0.3f);
  gs_ui_begin(g, g_w, g_h, 1);
  gs_cmd(g, STATE2D, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, FILL, 0, (float)(g_w - 180), 0, (float)g_w, (float)g_h, 0.25f, 0.25f, 0.3f, 1);
  for (int i = 0; i < 12; i++) gs_cmd(g, FRAME, 0, (float)(g_w - 170 + i), 10 + 14 * (float)i, (float)(g_w - 20), 20 + 14 * (float)i, 1, 0.1f * (float)i, 0, 0.6f);
  gs_dock(g, g_w - 180, g_w, g_h, g_w);
  snap(g, "dock_draw");
  memcpy(first, g_px, sizeof first);
  gs_canvas(g, NT, 0, g_w - 180, g_h, 50, 60, 1, 0.15f, 0.2f, 0.3f);
  gs_ui_begin(g, g_w, g_h, 1);
  dock_quad(g, (float)(g_w - 180), (float)g_w, (float)g_h);
  gs_cmd(g, FILL, 0, 20, 20, 60, 50, 1, 0, 0, 0.5f);
  snap(g, "dock_copy");
  int same = 1;
  for (int y = 0; y < g_h; y++) same &= memcmp(first + (size_t)(y * g_w + g_w - 180) * 3, g_px + (size_t)(y * g_w + g_w - 180) * 3, 180 * 3) == 0;
  claim(same, "yedekten cizilen dock cizilenle bit bit ayni");
  /* solda; pencere genisler, dock yeniden cizilmez */
  gs_canvas(g, NT, 150, g_w - 150, g_h, 50, 60, 1, 0.15f, 0.2f, 0.3f);
  gs_ui_begin(g, g_w, g_h, 1);
  shapes(g, 0);
  gs_dock(g, 0, 150, g_h, g_w);
  snap(g, "dock_left");
  fit(g, g_w + 120, g_h);
  gs_canvas(g, NT, 150, g_w - 150, g_h, 50, 60, 1, 0.15f, 0.2f, 0.3f);
  gs_ui_begin(g, g_w, g_h, 1);
  dock_quad(g, 0, 150, (float)g_h);
  snap(g, "dock_widened");
}

static void sizes(Gfx *g) {
  static const int s[][2] = {{333, 217}, {1, 1}, {800, 600}, {64, 700}, {600, 400}};
  static const char *const name[] = {"size_odd", "size_one", "size_big", "size_tall", "size_back"};
  for (int i = 0; i < 5; i++) {
    fit(g, s[i][0], s[i][1]);
    canvas(g, 100, 80, 0.8f, 0.7f);
    shapes(g, 0);
    snap(g, name[i]);
  }
}

int scene_run(Gfx *g, const char *dir) {
  g_dir = dir;
  fit(g, 600, 400);
  for (int t = 0; t < NT; t++)
    if (!gfx_tile_create(t, NT - t, g)) { fprintf(stderr, "tile %d kurulamadi\n", t); return -1; }
  dabs(g);
  zooms(g);
  undo(g);
  ui(g);
  dock(g);
  sizes(g);
  return g_bad ? -g_bad : g_n;
}
