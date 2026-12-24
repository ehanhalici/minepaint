/* tests/surf_cpu_win32/surf_main.c
 * Win32 + CPU yuzeyinin (src/surf_cpu_win32) surucusu: komutlari stdin'den okur, her komuta stdout'a tek satir yanit verir;
 * tests/surf_cpu_win32/surf_test.py surer. Pencere: (0, 0)'da cercevesiz WS_POPUP. Linux'ta ayni kaynak penceresiz derlenir ve ayni
 * sahnenin goruntusunu verir (iki hedefin gfx_cpu'su ayni pikselleri uretmeli).
 *   size W H          pencere ve goruntu boyutu (gfx_win_fit)
 *   image W H         yalniz goruntu boyutu: pencere oldugu gibi kalir
 *   pattern SEED      goruntuye her pikseli ayri bir desen
 *   paint RRGGBB      pencerenin istemci alani duz renge boyanir (GDI)
 *   rects (8 sayi)    ax0 ax1 ay0 ay1 bx0 bx1 by0 by1 dikdortgenleri gonderilir (gfx_win_present)
 *   scene SEED        gfx_cpu ile rastgele tuval + arayuz karesi, gonderim
 *   storm N           N gonderim (GDI tutamaci sizarsa GetDC sonunda NULL doner)
 *   show K            ShowWindow(K); K = 0 gizle, 6 simge durumu, 9 geri
 *   destroy           pencere yikilir (tutamac gecersiz)
 *   dump YOL          goruntu: "W H\n" + W*H*4 bayt BGRX
 *   quit
 * Yanit: "ok <sonuc> <force> <log sayisi> <w> <h> <SetDIBitsToDevice'in son donusu>". */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct Gfx Gfx;
Gfx *scn_new(void);
void scn_free(Gfx *g);
uint8_t *scn_frame(Gfx *g);
int gfx_tile_create(int t, int need, Gfx *g);
void *gfx_resize(int w, int h, Gfx *g);
void scn_dab(Gfx *g, int t, int tx, int ty, int erase, float x, float y, float r, float cr, float cg, float cb, float opq);
void scn_open(Gfx *g, int vx, int w, int h, float cx, float cy, float zoom, float bg);
void scn_tile(Gfx *g, int t, int tx, int ty);
void scn_compose(Gfx *g, int w, int h, float scale);
void scn_ui(Gfx *g, int tag, int k, float x0, float y0, float x1, float y1, float r, float gg, float b, float a);
void scnc_send(int x0, int x1, int y0, int y1);
void scnc_send(int x0, int x1, int y0, int y1) { (void)x0; (void)x1; (void)y0; (void)y1; }

static int g_logs;
void log_error(void *msg);
void log_error(void *msg) { g_logs++; fprintf(stderr, "%s\n", (const char *)msg); }

static int g_w, g_h;
static uint32_t rng;
static uint32_t rnd(void) { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
static float rf(float lo, float hi) { return lo + (hi - lo) * (float)(rnd() % 100000) / 100000.0f; }

#ifdef _WIN32
void *srf_open(void *link, void *h);
void srf_close(void *link, void *s);
void srf_fit(void *conn, void *s, int w, int ht, Gfx *g);
void srf_present(void *conn, void *s, Gfx *g);
int srf_fate(void *s);
void srf_rects(Gfx *g, int ax0, int ax1, int ay0, int ay1, int bx0, int bx1, int by0, int by1);
int srf_force(Gfx *g);
static int g_ret = -1;
static HWND g_hwnd;
/* W32_CONN ve W32_LINK'in yerine: yuzey yalniz ilk alani (HWND) okur (win_state.sats), gerisi sifirdir. */
static void *g_conn[64], *g_link[8];
static void *g_surf;

/* Uretilen kodun iki GDI cagrisi buradan gecer (tests/surf_cpu_win32/surf_test.py -D ile adlandirir): donusu kaydeder; g_fault
 * istenirse Windows'un hatasini taklit eder. 1: hicbir satir gitmez, 2: bir satir eksik doner, 3: baglam birakilir ama 0 doner. */
static int g_fault;
int probe_ReleaseDC(HWND w, HDC dc);
int probe_ReleaseDC(HWND w, HDC dc) {
  int r = ReleaseDC(w, dc);
  return g_fault == 3 ? 0 : r;
}
int probe_SetDIBitsToDevice(HDC dc, int xd, int yd, DWORD w, DWORD h, int xs, int ys, UINT start, UINT lines, const void *bits,
                            const BITMAPINFO *bi, UINT use);
int probe_SetDIBitsToDevice(HDC dc, int xd, int yd, DWORD w, DWORD h, int xs, int ys, UINT start, UINT lines, const void *bits,
                            const BITMAPINFO *bi, UINT use) {
  if (g_fault == 1) return g_ret = 0;
  g_ret = SetDIBitsToDevice(dc, xd, yd, w, h, xs, ys, start, lines, bits, bi, use) - (g_fault == 2);
  return g_ret;
}

static void pump(void) {
  MSG m;
  while (PeekMessageW(&m, NULL, 0, 0, PM_REMOVE)) { TranslateMessage(&m); DispatchMessageW(&m); }
  GdiFlush();
}
static void window_open(void) {
  WNDCLASSW c = {0};
  c.lpfnWndProc = DefWindowProcW;
  c.hInstance = GetModuleHandleW(NULL);
  c.lpszClassName = L"mp_surf_test";
  RegisterClassW(&c);
  g_hwnd = CreateWindowExW(0, c.lpszClassName, L"mp", WS_POPUP | WS_VISIBLE, 0, 0, 64, 64, NULL, NULL, c.hInstance, NULL);
  if (g_hwnd == NULL) { fprintf(stderr, "CreateWindowExW %lu\n", GetLastError()); exit(3); }
  g_surf = srf_open(g_link, g_hwnd);
}
static void window_size(int w, int h) { SetWindowPos(g_hwnd, NULL, 0, 0, w, h, SWP_NOZORDER | SWP_NOACTIVATE); }
static void fit(Gfx *g) { g_conn[0] = g_hwnd; srf_fit(g_conn, g_surf, g_w, g_h, g); }
static void present(Gfx *g) { g_conn[0] = g_hwnd; srf_present(g_conn, g_surf, g); }
static void paint(unsigned rgb) {
  RECT r;
  HDC dc = GetDC(g_hwnd);
  HBRUSH b = CreateSolidBrush(RGB(rgb >> 16 & 255, rgb >> 8 & 255, rgb & 255));
  GetClientRect(g_hwnd, &r);
  FillRect(dc, &r, b);
  DeleteObject(b);
  ReleaseDC(g_hwnd, dc);
}
#else
static void pump(void) {}
static void window_open(void) {}
static void window_size(int w, int h) { (void)w; (void)h; }
static void fit(Gfx *g) { gfx_resize(g_w, g_h, g); }
static void present(Gfx *g) { (void)g; }
#endif

/* Rastgele kare: dab'lar, tuval, doldurma, cerceve, yelpaze, kose alfasi. */
#define NT 4
static void scene(Gfx *g, uint32_t seed) {
  static int made;
  rng = seed * 2654435761u | 1;
  for (; made < NT; made++) gfx_tile_create(made, 1, g);
  for (int i = 0; i < 12; i++) {
    float x = rf(-300, 700), y = rf(-300, 500), r = rf(1, 60), a = rf(0, 1), b = rf(0, 1), c = rf(0, 1), q = rf(0.1f, 1);
    int e = rnd() % 4 == 0;
    for (int t = 0; t < NT; t++) scn_dab(g, t, t % 2 - 1, t / 2 - 1, e, x, y, r, a, b, c, q);
  }
  float zoom = rf(0.3f, 3), cx = rf(0, 300), cy = rf(0, 200);
  int dock = g_w > 200 ? (int)(rnd() % 120) : 0;
  scn_open(g, 0, g_w - dock, g_h, cx, cy, zoom, 0.07f);
  for (int t = 0; t < NT; t++) scn_tile(g, t, t % 2 - 1, t / 2 - 1);
  scn_compose(g, g_w, g_h, 1);
  if (dock) scn_ui(g, 0, 0, (float)(g_w - dock), 0, (float)g_w, (float)g_h, 0.1f, 0.2f, 0.3f, 1);
  for (int k = 0; k < 5; k++) {
    float x = rf(0, 600), y = rf(0, 400), w = rf(0, 90), h = rf(0, 60), a = rf(0, 1), b = rf(0, 1), c = rf(0, 1), q = rf(0, 1);
    scn_ui(g, (int)(rnd() % 2), 0, x, y, x + w, y + h, a, b, c, q);
    scn_ui(g, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0);
    for (int i = 0; i < 5; i++) {
      float vx = x + rf(-30, 30), vy = y + rf(-30, 30);
      scn_ui(g, 3, 0, vx, vy, 0, 0, 1, rf(0, 1), 0, 0.6f);
    }
    scn_ui(g, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  }
}

static void pattern(Gfx *g, uint32_t seed) {
  uint8_t *p = scn_frame(g);
  for (int y = 0; y < g_h; y++)
    for (int x = 0; x < g_w; x++, p += 4) {
      uint32_t v = ((uint32_t)(y * g_w + x) * 2654435761u + seed * 40503u) >> 8;
      p[0] = v & 255; p[1] = v >> 8 & 255; p[2] = v >> 16 & 255;
    }
}

static int dump(Gfx *g, const char *path) {
  FILE *f = fopen(path, "wb");
  if (f == NULL) return 0;
  fprintf(f, "%d %d\n", g_w, g_h);
  size_t n = fwrite(scn_frame(g), 4, (size_t)g_w * (size_t)g_h, f);
  return fclose(f) == 0 && n == (size_t)g_w * (size_t)g_h;
}

int main(void) {
  char line[1024], cmd[16], path[900];
  int a[8];
  Gfx *g = scn_new();
  window_open();
  while (fgets(line, sizeof line, stdin) != NULL) {
    if (sscanf(line, "%15s", cmd) != 1) continue;
    if (!strcmp(cmd, "quit")) break;
    int bad = 0;
    unsigned u = 0;
    if (!strcmp(cmd, "size") && sscanf(line, "%*s %d %d", &a[0], &a[1]) == 2) { g_w = a[0]; g_h = a[1]; window_size(g_w, g_h); fit(g); }
    else if (!strcmp(cmd, "image") && sscanf(line, "%*s %d %d", &a[0], &a[1]) == 2) { g_w = a[0]; g_h = a[1]; fit(g); }
    else if (!strcmp(cmd, "pattern") && sscanf(line, "%*s %u", &u) == 1) pattern(g, u);
    else if (!strcmp(cmd, "scene") && sscanf(line, "%*s %u", &u) == 1) { fit(g); scene(g, u); present(g); }
    else if (!strcmp(cmd, "dump") && sscanf(line, "%*s %899s", path) == 1) bad = !dump(g, path);
#ifdef _WIN32
    else if (!strcmp(cmd, "paint") && sscanf(line, "%*s %x", &u) == 1) paint(u);
    else if (!strcmp(cmd, "rects") && sscanf(line, "%*s %d %d %d %d %d %d %d %d", a, a + 1, a + 2, a + 3, a + 4, a + 5, a + 6, a + 7) == 8) {
      fit(g); /* onceki karenin hatasi burada loglanir */
      srf_rects(g, a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7]);
      present(g);
    }
    else if (!strcmp(cmd, "storm") && sscanf(line, "%*s %d", &a[0]) == 1)
      for (int i = 0; i < a[0]; i++) {
        srf_rects(g, i % g_w, g_w, i % g_h, g_h, 0, 1, 0, 1);
        present(g);
        if (srf_fate(g_surf) != 0) { bad = 1; break; }
      }
    else if (!strcmp(cmd, "show") && sscanf(line, "%*s %d", &a[0]) == 1) ShowWindow(g_hwnd, a[0]);
    else if (!strcmp(cmd, "destroy")) DestroyWindow(g_hwnd);
    else if (!strcmp(cmd, "fault") && sscanf(line, "%*s %d", &a[0]) == 1) g_fault = a[0];
    else if (!strcmp(cmd, "nowindow")) bad = srf_open(g_link, NULL) != NULL;
#endif
    else bad = 1;
    pump();
#ifdef _WIN32
    printf("%s %d %d %d %d %d %d\n", bad ? "bad" : "ok", srf_fate(g_surf), srf_force(g), g_logs, g_w, g_h, g_ret);
#else
    printf("%s\n", bad ? "bad" : "ok");
#endif
    fflush(stdout);
  }
#ifdef _WIN32
  srf_close(g_link, g_surf);
#endif
  scn_free(g);
  return 0;
}
