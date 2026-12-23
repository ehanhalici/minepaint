/* tests/gfx_cpu/cam_main.c
 * Kameranin bellek kapisi: GERCEK canvas (src/canvas), firca motoru ve CPU deposu (gfx_cpu/cpu_store.dats); calloc
 * baglayici --wrap ile sarilidir ve istenen anda NULL doner. Iddialar:
 *   1. ring_need / ring_missing (canvas/tile_pure.sats), TAM SAYIM: halkanin 2^9 doluluk hali, odagin her eksende ic /
 *      en kucuk / en buyuk koordinatta olmasi ve cevredeki 5 x 5 tile (iki katman) icin C modeliyle ayni. Halkanin
 *      icindeki eksik tile icin gereken, eksik sayisidir ve >= 1'dir: degismezin (yedek >= eksik) sagladigi kadardir.
 *   2. Rastgele kaydirma / tekerlek ve rastgele bellek yetmezligi: istek basarisizsa kamera son kabul edilen kameradir
 *      (bit bit), degilse onerilen kameradir; tikaniklik bir kez bildirilir; geri kaydirma calisir.
 *   3. Kamera nerede durursa dursun, bellek TAMAMEN yokken o karenin ve sekiz komsusunun hepsine cizilir: her tile kurulur,
 *      baska tile kurulmaz.
 *   4. Geri al halkasi: acilistan sonra hic bellek yokken her vurus kaydedilir, halka basa sarar (en eski degisiklik
 *      ezilir) ve kalanlar geri / ileri alininca butun tile pikselleri bit bit doner; bellek gelince halka buyur.
 * Son satir (stderr): `gfx_cpu_camera: total=N fail=0`. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ext# yuzler (kanitlar C'de silinir) */
void *brush_arena_new(void);
void brush_arena_free(void *ba);
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void *canvas_arena_new(void *ba);
void canvas_arena_free(void *ca);
void *gfx_new(void);
void gfx_free(void *g);
int canvas_create(int brush, void *ca);
void cv_render(int raw, int w, int h, void *ca, void *gfx);
void cv_on_wheel(int raw, int mx, int my, int dy, void *ca);
void cv_on_mouse_down(int raw, float mx, float my, void *g, float pressure, double now, void *ca, void *gfx);
void cv_on_mouse_move(int raw, float mx, float my, void *g, float pressure, double now, void *ca, void *gfx);
void cv_on_mouse_up(int raw, float mx, float my, void *g, double now, void *ca, void *gfx);
void cv_settle_camera(int raw, void *ca, void *gfx);
int cv_take_memory_short(void *ca);
void cv_undo(int raw, void *ca, void *gfx);
void cv_redo(int raw, void *ca, void *gfx);
int cv_take_history_overflow(void *ca);
void cv_set_brush_setting(int raw, int id, float v, void *ca);
#define G_PAN ((void *)1)
#define G_PAINT ((void *)2)
/* cam_glue.dats */
int camt_put(int *table, int *txs, int *tys, int l, int n, int tx, int ty);
int camt_ring(int *table, int *txs, int *tys, int known, int fl, int fx, int fy, int l, int tx, int ty);
void camt_view(void *g, float *x, float *y, float *z);
int camt_spare(void *g);
int camt_has(void *g, int t);
uint8_t *camt_px(void *g, int t);

#define DL(n) void n(void);
#include "cam_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "cam_dl.h"
#undef DL

static long g_total, g_fail;
static void check(int ok, const char *what, long k) {
  g_total++;
  if (!ok && ++g_fail < 30) fprintf(stderr, "FAIL #%ld: %s\n", k, what);
}
void *__real_calloc(size_t n, size_t sz);
void *__wrap_calloc(size_t n, size_t sz);
static int g_ok_left = -1, g_denied; /* g_ok_left: bu kadar istek sonra NULL (-1: sinirsiz) */
void *__wrap_calloc(size_t n, size_t sz) {
  if (g_ok_left == 0) { g_denied++; return NULL; }
  if (g_ok_left > 0) g_ok_left--;
  return __real_calloc(n, sz);
}
static uint32_t rng = 4242;
static uint32_t rnd(void) { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
static int ri(int lo, int hi) { return lo + (int)(rnd() % (uint32_t)(hi - lo + 1)); }

/* --- 1. tam sayim --- */
#define TCM 1048576 /* TILE_COORD_MAX */
#define TILE_ARR 16384
#define TABLE_ARR 32768
static void ring_all(void) {
  static int table[TABLE_ARR], txs[TILE_ARR], tys[TILE_ARR];
  static const int C[3] = {7, -TCM, TCM};
  for (int c = 0; c < 9; c++)
    for (int mask = 0; mask < 512; mask++) {
      int fx = C[c % 3], fy = C[c / 3], n = 0, miss = 0;
      memset(table, 0xff, sizeof table); /* NO_ENTRY = -1 */
      check(camt_put(table, txs, tys, 1, 0, fx, fy) == 1, "obur katman", mask); /* katman 1'deki tile sayilmaz */
      for (int i = 0; i < 9; i++) {
        int x = fx + i % 3 - 1, y = fy + i / 3 - 1;
        if (abs(x) > TCM || abs(y) > TCM) continue;
        if (mask >> i & 1) check(camt_put(table, txs, tys, 0, n++, x, y) == 1, "tile", i); else miss++;
      }
      check(camt_ring(table, txs, tys, 0, 0, fx, fy, 0, fx, fy) == 1, "odak yok: halka bos", mask);
      for (int j = 0; j < 50; j++) {
        int dx = j % 5 - 2, dy = j / 5 % 5 - 2, l = j / 25, x = fx + dx, y = fy + dy;
        if (abs(x) > TCM || abs(y) > TCM) continue;
        int in = l == 0 && abs(dx) <= 1 && abs(dy) <= 1;
        if (in && (mask >> ((dy + 1) * 3 + dx + 1) & 1)) continue; /* kurulu tile yeniden kurulmaz */
        check(camt_ring(table, txs, tys, 1, 0, fx, fy, l, x, y) == miss * 100 + (in ? miss : miss + 1), "halka", mask * 50 + j);
        check(!in || miss >= 1, "eksik tile eksiklerden biridir", mask);
      }
    }
}

/* --- 2, 3. gercek canvas --- */
static int cv;
static void *ca, *gfx;
static double now = 100;
enum { W = 1000, H = 900 };
typedef struct { float x, y, z; } Cam;
static Cam view(void) {
  Cam c;
  cv_render(cv, W, H, ca, gfx);
  camt_view(gfx, &c.x, &c.y, &c.z);
  return c;
}
static int same(Cam a, Cam b) { return memcmp(&a, &b, sizeof a) == 0; }

/* Gorunumun ortasindaki tile (eksen 0: x, 1: y). */
static int tile_of(Cam c, int axis) {
  return (int)floor((axis ? H * 0.5 - (double)c.y : W * 0.5 - (double)c.x) / (double)c.z / 1024);
}

static int made[4096][2], nmade;
static void made_add(int x, int y) {
  for (int i = 0; i < nmade; i++) if (made[i][0] == x && made[i][1] == y) return;
  made[nmade][0] = x; made[nmade][1] = y; nmade++;
}
static int count_tiles(void) { int n = 0; for (int t = 0; t < 4096; t++) n += camt_has(gfx, t); return n; }

/* Bellek hic yokken odagin 3 x 3 tile'inin ortalarindan gecen tek vurus. */
static void paint_ring(Cam c, int k) {
  int fx = tile_of(c, 0), fy = tile_of(c, 1);
  g_ok_left = 0;
  for (int i = 0; i < 9; i++) {
    int row = i / 3, col = row == 1 ? 2 - i % 3 : i % 3, tx = fx + col - 1, ty = fy + row - 1;
    float sx = ((float)tx * 1024 + 512) * c.z + c.x, sy = ((float)ty * 1024 + 512) * c.z + c.y;
    now += 0.05;
    if (i == 0) cv_on_mouse_down(cv, sx, sy, G_PAINT, 0.8f, now, ca, gfx);
    else cv_on_mouse_move(cv, sx, sy, G_PAINT, 0.8f, now, ca, gfx);
    if (i == 8) cv_on_mouse_up(cv, sx, sy, G_PAINT, now + 0.05, ca, gfx);
    cv_settle_camera(cv, ca, gfx);
    made_add(tx, ty);
  }
  g_ok_left = -1;
  check(count_tiles() == nmade, "bellek yokken kare ve sekiz komsusu cizilir, baska tile kurulmaz", k);
  check(same(view(), c), "cizerken kamera degismez", k);
}

static void camera(void) {
  void *ba = brush_arena_new();
  int b = minepaint_brush_new(ba), told = 0, held = 0, moved = 0;
  minepaint_brush_apply_startup(b, ba);
  ca = canvas_arena_new(ba);
  gfx = gfx_new();
  cv = canvas_create(b, ca);
  cv_set_brush_setting(cv, 3, 3.0f, ca); /* yaricap e^3 dunya birimi */
  view();
  cv_settle_camera(cv, ca, gfx);
  Cam at = view();
  check(camt_spare(gfx) == 9, "acilista bir kare ve sekiz komsusu ayrilir", camt_spare(gfx));
  paint_ring(at, -1);
  for (int k = 0; k < 1500; k++) {
    int op = ri(0, 9), dx = ri(-1500, 1500), dy = ri(-1500, 1500);
    g_ok_left = ri(0, 2) ? -1 : ri(0, 4);
    g_denied = 0;
    if (op < 8) {
      now += 0.01;
      cv_on_mouse_down(cv, 400, 300, G_PAN, 0.8f, now, ca, gfx);
      cv_settle_camera(cv, ca, gfx);
      cv_on_mouse_move(cv, (float)(400 + dx), (float)(300 + dy), G_PAN, 0.8f, now, ca, gfx);
      cv_settle_camera(cv, ca, gfx);
      cv_on_mouse_up(cv, (float)(400 + dx), (float)(300 + dy), G_PAN, now, ca, gfx);
    } else
      cv_on_wheel(cv, ri(0, W), ri(0, H), at.z < 0.3f ? -1 : at.z > 4 ? 1 : ri(0, 1) * 2 - 1, ca);
    cv_settle_camera(cv, ca, gfx);
    int shrt = cv_take_memory_short(ca);
    g_ok_left = -1;
    Cam c = view();
    if (g_denied) {
      check(same(c, at), "bellek yetmedi: kamera son kabul edilen yerde", k);
      check(shrt == !told, "tikaniklik bir kez bildirilir", k);
      told = 1; held++;
    } else {
      check(!shrt, "bellek yetti: bildirim yok", k);
      if (op < 8) check(fabsf(c.x - at.x - (float)dx) < 0.51f && fabsf(c.y - at.y - (float)dy) < 0.51f && c.z == at.z, "kaydirma uygulanir", k);
      told &= tile_of(c, 0) == tile_of(at, 0) && tile_of(c, 1) == tile_of(at, 1); /* yeni kareye gecince sifirlanir */
      moved++;
    }
    at = c;
    if (k % 4 == 0 && nmade < 4000) paint_ring(at, k);
  }
  check(held > 100 && moved > 500, "iki kol da calisti", held);
  /* sayi olmayan kamera: odak yok, kabul edilir; cizim ve sonraki olaylar tanimlidir */
  cv_on_mouse_down(cv, 0, 0, G_PAN, 0.8f, now, ca, gfx);
  cv_on_mouse_move(cv, nanf(""), 0, G_PAN, 0.8f, now, ca, gfx);
  g_ok_left = 0;
  cv_settle_camera(cv, ca, gfx);
  check(!cv_take_memory_short(ca), "NaN kamera bellek istemez", 0);
  g_ok_left = -1;
  view();
  canvas_arena_free(ca);
  gfx_free(gfx);
  fprintf(stderr, "kamera: durdu %d, kaydi %d, tile %d\n", held, moved, nmade);
}

static uint64_t pixels(void) {
  uint64_t h = 1469598103934665603ull;
  for (int t = 0; t < 9; t++) {
    if (!camt_has(gfx, t)) continue;
    const uint64_t *p = (const uint64_t *)(const void *)camt_px(gfx, t);
    for (int i = 0; i < 1024 * 1024 / 2; i++) h = (h ^ p[i]) * 1099511628211ull, h ^= h >> 29;
  }
  return h;
}
/* k. vurus: her biri baska yerde, uzun bir cizgi (onlarca 64 x 64 blok). */
static void stroke(int k) {
  float x = (float)(60 + k * 97 % 500), y = (float)(60 + k * 61 % 700);
  now += 0.2;
  cv_on_mouse_down(cv, x, y, G_PAINT, 0.8f, now, ca, gfx);
  for (int i = 1; i <= 8; i++) cv_on_mouse_move(cv, x + (float)i * 45, y + (float)(i % 3) * 20, G_PAINT, 0.8f, now + i * 0.02, ca, gfx);
  cv_on_mouse_up(cv, x + 360, y + 20, G_PAINT, now + 0.18, ca, gfx);
}
static void undo_ring(void) {
  enum { N = 60 };
  static uint64_t h[N + 1];
  void *ba = brush_arena_new();
  int b = minepaint_brush_new(ba), kept = 0;
  minepaint_brush_apply_startup(b, ba);
  ca = canvas_arena_new(ba);
  gfx = gfx_new();
  cv = canvas_create(b, ca);
  cv_set_brush_setting(cv, 3, 3.0f, ca);
  view();
  cv_settle_camera(cv, ca, gfx);
  g_ok_left = 0; g_denied = 0;
  h[0] = pixels();
  for (int k = 0; k < N; k++) {
    stroke(k);
    h[k + 1] = pixels();
    check(h[k + 1] != h[k], "bellek yokken vurus cizilir", k);
    check(!cv_take_history_overflow(ca), "bellek yokken vurus kaydedilir", k);
  }
  check(g_denied > 0, "yeni parca istendi ve gelmedi", g_denied);
  while (kept < N) {
    cv_undo(cv, ca, gfx);
    if (pixels() == h[N - kept]) break; /* geri alinacak kayit kalmadi */
    kept++;
    check(pixels() == h[N - kept], "geri al: onceki pikseller bit bit", kept);
  }
  check(kept >= 5 && kept < N, "son degisiklikler durur, bastakiler ezilmistir", kept);
  for (int i = kept; i > 0; i--) {
    cv_redo(cv, ca, gfx);
    check(pixels() == h[N - i + 1], "yinele: sonraki pikseller bit bit", i);
  }
  g_ok_left = -1;
  for (int k = 0; k < N; k++) { stroke(k); h[k + 1] = pixels(); }
  for (int k = N; k-- > 0;) { cv_undo(cv, ca, gfx); if (k) check(pixels() == h[k], "bellek gelince halka buyur: hepsi geri alinir", k); }
  canvas_arena_free(ca);
  gfx_free(gfx);
  fprintf(stderr, "halka: bellek yokken %d vurustan son %d'i geri alindi\n", N, kept);
}

int main(void) {
#define DL(n) n();
#include "cam_dl.h"
#undef DL
  ring_all();
  camera();
  undo_ring();
  fprintf(stderr, "gfx_cpu_camera: total=%ld fail=%ld\n", g_total, g_fail);
  return g_fail != 0;
}
