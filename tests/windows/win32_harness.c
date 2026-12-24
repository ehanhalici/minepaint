/* tests/windows/win32_harness.c
 * Win32 pencere arka ucunun deterministik kosum takimi (tests/windows/run.sh derler; Windows ve wine GEREKMEZ; ASan + UBSan).
 *
 * GERCEK birimler baglanir: src/win_win32/ *.dats, window/input.dats, win/win_event_pure.dats, ui/ui_scale.dats. Sahte olan yalniz
 * user32/kernel32'dir: bu dosya tek pencereli kucuk bir Windows'tur (kuyruk, dogrudan cagrilan iletiler, zamanlayici, yakalama, odak,
 * kipli dongu, kalem tablosu). Senaryo girdiyi verir, driver.dats olaylari okur, cikan metin beklenenle bire bir karsilastirilir.
 * Kipli dongu gercegi gibidir: kuyrugu kendisi bosaltir, her iletiyi pencere islevine verir.
 */
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "emit.h"

static int g_total, g_fail;
static void check(int ok, const char *fmt, ...) {
  va_list ap;
  g_total++;
  if (!ok) g_fail++;
  printf("%s ", ok ? "ok  " : "FAIL");
  va_start(ap, fmt);
  vprintf(fmt, ap);
  va_end(ap);
  printf("\n");
}

/* ------------------------------------------------------------------ cikti */
static char g_out[1 << 20];
static size_t g_len;
void drv_line(const char *s) {
  g_len += (size_t)snprintf(g_out + g_len, sizeof g_out - g_len, "%s;", s);
  if (g_len >= sizeof g_out) abort();
}
static char g_log[4096];
void log_error(char *s) { strncat(g_log, s, sizeof g_log - strlen(g_log) - 1); }

/* ------------------------------------------------------------------ sahte Windows */
#define QMAX 8192
static int win_object;
#define WIN ((HWND)&win_object)
static struct {
  WNDPROC proc;
  int alive, class_live, shown, extra_bytes;
  LONG extra[2];
  int cw, ch, ox, oy;      /* istemci alani: boyut, ekrandaki yeri */
  UINT dpi;
  HWND focus, capture;
  int paint;
  MSG q[QMAX];
  int head, tail;
  struct { UINT_PTR id; int on; } timer[8];
  int timers_set;
  int quit;
  DWORD now;
  short keys[256];
  int key_menu;            /* DefWindowProcW menu dongusune girdi: gercekte program donardi */
  int destroyed_by_close;  /* DefWindowProcW WM_CLOSE aldi: pencere yok olurdu */
  int def_calls, dispatched_touch;
  LRESULT gesture;
  int post_fails, posts_refused, peeks;
  void (*modal)(void);     /* WM_NCLBUTTONDOWN: kipli dongunun icinde olanlar */
  void (*in_peek)(void);   /* siradaki PeekMessageW'nin icinde olanlar */
  /* kalem */
  int type_ok, info_ok, hist_ok, hist_n, hist_calls;
  DWORD type;
  POINTER_PEN_INFO hist[128];
  /* hata yollari */
  int dpi_fail, class_fail, create_fail, rect_fail, setpos_fail, title_fail, destroy_fail;
  int min_w, min_h;
} W;

static LRESULT send(UINT m, WPARAM w, LPARAM l) { return W.proc(WIN, m, w, l); }
static void queue(HWND h, UINT m, WPARAM w, LPARAM l) {
  if (W.tail == QMAX) abort();
  W.q[W.tail++] = (MSG){.hwnd = h, .message = m, .wParam = w, .lParam = l, .time = W.now};
}
static void post(UINT m, WPARAM w, LPARAM l) { queue(WIN, m, w, l); }
static LPARAM xy(int x, int y) { return (LPARAM)(uint32_t)(((uint32_t)(uint16_t)(int16_t)y << 16) | (uint16_t)(int16_t)x); }
static WPARAM hilo(int hi, int lo) { return (WPARAM)(((uint32_t)(uint16_t)hi << 16) | (uint16_t)lo); }

BOOL SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT c) { return !W.dpi_fail || (W.dpi_fail == 1 && c == DPI_AWARENESS_CONTEXT_SYSTEM_AWARE); }
HINSTANCE GetModuleHandleW(LPCWSTR n) { return n ? NULL : (HINSTANCE)&g_total; }
int MultiByteToWideChar(UINT cp, DWORD f, const char *s, int n, WCHAR *out, int cap) {
  int k = (int)strlen(s) + 1, i;
  if (cp != CP_UTF8 || f || n != -1 || k > cap || (W.title_fail && !strcmp(s, "MinePaint"))) return 0;
  for (i = 0; i < k; i++) out[i] = (WCHAR)s[i];
  return k;
}
HCURSOR LoadCursorW(HINSTANCE i, LPCWSTR n) { return (!i && n == IDC_CROSS) ? (HCURSOR)&g_fail : NULL; }
ATOM RegisterClassExW(const WNDCLASSEXW *c) {
  if (W.class_fail || c->cbSize != sizeof *c || !c->hCursor || c->hbrBackground || c->cbWndExtra != 8 || c->lpszClassName[0] != 'M') return 0;
  W.proc = c->lpfnWndProc;
  W.extra_bytes = c->cbWndExtra;
  W.class_live = 1;
  return 1;
}
BOOL UnregisterClassW(LPCWSTR n, HINSTANCE i) {
  if (!W.class_live || W.alive || n[0] != 'M' || i != (HINSTANCE)&g_total) return 0;
  W.class_live = 0;
  return 1;
}
static void ask_min(void) {
  MINMAXINFO mm;
  memset(&mm, 0, sizeof mm);
  mm.ptMinTrackSize.x = 136;
  mm.ptMinTrackSize.y = 39;
  send(WM_GETMINMAXINFO, 0, (LPARAM)(intptr_t)&mm);
  W.min_w = (int)mm.ptMinTrackSize.x;
  W.min_h = (int)mm.ptMinTrackSize.y;
}
static void resized(int w, int h) { W.cw = w; W.ch = h; send(WM_SIZE, 0, xy(w, h)); W.paint = 1; }
HWND CreateWindowExW(DWORD ex, LPCWSTR c, LPCWSTR t, DWORD st, int x, int y, int w, int h, HWND p, HMENU m, HINSTANCE i, void *a) {
  if (W.create_fail || !W.class_live || ex || p || m || a || !i || st != WS_OVERLAPPEDWINDOW || c[0] != 'M' || (t[0] != 'M' && !W.title_fail)) return NULL;
  if (x != CW_USEDEFAULT || y != CW_USEDEFAULT) return NULL;
  W.alive = 1;
  ask_min();               /* gercek Windows da WM_GETMINMAXINFO'yu pencere kurulurken gonderir */
  resized(w - 16, h - 39);
  return WIN;
}
BOOL DestroyWindow(HWND h) {
  if (h != WIN || !W.alive || W.destroy_fail) return 0;
  if (W.focus == WIN) { W.focus = NULL; send(WM_KILLFOCUS, 0, 0); }
  W.alive = 0;
  return 1;
}
BOOL ShowWindow(HWND h, int how) {
  if (h != WIN || how != SW_SHOWDEFAULT) abort();
  W.shown = 1; W.focus = WIN; W.paint = 1;
  return 0;
}
/* Cerceve: her olcekte 8 + 8 yatay, 31 + 8 dikey pikselin dpi/96 kati. */
static int edge(UINT dpi, int v) { return v * (int)dpi / 96; }
BOOL AdjustWindowRectExForDpi(RECT *r, DWORD st, BOOL menu, DWORD ex, UINT dpi) {
  if (W.rect_fail || st != WS_OVERLAPPEDWINDOW || menu || ex) return 0;
  r->left -= edge(dpi, 8); r->right += edge(dpi, 8); r->top -= edge(dpi, 31); r->bottom += edge(dpi, 8);
  return 1;
}
BOOL SetWindowPos(HWND h, HWND after, int x, int y, int w, int hh, UINT f) {
  if (h != WIN || after || !(f & SWP_NOZORDER) || !(f & SWP_NOACTIVATE)) abort();
  if (W.setpos_fail) return 0;
  if (!(f & SWP_NOMOVE)) { W.ox = x + edge(W.dpi, 8); W.oy = y + edge(W.dpi, 31); }
  resized(w - 2 * edge(W.dpi, 8), hh - edge(W.dpi, 31) - edge(W.dpi, 8));
  return 1;
}
UINT GetDpiForWindow(HWND h) { return h == WIN ? W.dpi : 0; }
LONG GetWindowLongW(HWND h, int i) { if (h != WIN || i < 0 || i % 4 || i + 4 > W.extra_bytes) abort(); return W.extra[i / 4]; }
LONG SetWindowLongW(HWND h, int i, LONG v) { LONG o = GetWindowLongW(h, i); W.extra[i / 4] = v; return o; }

/* Yakalama baska pencereye gecti ya da birakildi. */
static void lose_capture(void) { if (W.capture) { W.capture = NULL; send(0x0215 /* WM_CAPTURECHANGED */, 0, 0); } }
static int next_message(MSG *m) {
  int i;
  if (W.head < W.tail) { *m = W.q[W.head++]; if (W.head == W.tail) W.head = W.tail = 0; return 1; }
  if (W.quit) { W.quit = 0; *m = (MSG){.message = WM_QUIT, .time = W.now}; return 1; }
  if (W.paint) { *m = (MSG){.hwnd = WIN, .message = WM_PAINT, .time = W.now}; return 1; }
  for (i = 0; i < 8; i++)
    if (W.timer[i].on == 1) { W.timer[i].on = 2; *m = (MSG){.hwnd = WIN, .message = WM_TIMER, .wParam = W.timer[i].id, .time = W.now}; return 1; }
  return 0;
}
BOOL PeekMessageW(MSG *m, HWND h, UINT lo, UINT hi, UINT how) {
  if (h || lo || hi || how != PM_REMOVE) abort();
  W.peeks++;
  if (W.in_peek) { void (*f)(void) = W.in_peek; W.in_peek = NULL; f(); }
  return next_message(m);
}
/* Kipli dongu bir turu: kuyruktakilerin hepsi pencere islevine (win_pending gormez). Zamanlayici her turda yeniden atesler. */
static void modal_turn(void) {
  MSG m;
  int i, n = 0;
  for (i = 0; i < 8; i++) if (W.timer[i].on == 2) W.timer[i].on = 1;
  while (n++ < 64 && next_message(&m)) DispatchMessageW(&m);
  for (i = 0; i < 8; i++) if (W.timer[i].on == 2) W.timer[i].on = 1;
}
LRESULT DispatchMessageW(const MSG *m) {
  if (m->hwnd != WIN) return 0;
  if (m->message >= WM_POINTERUPDATE && m->message <= WM_POINTERUP) W.dispatched_touch++;
  return send(m->message, m->wParam, m->lParam);
}
LRESULT DefWindowProcW(HWND h, UINT m, WPARAM w, LPARAM l) {
  if (h != WIN) abort();
  W.def_calls++;
  switch (m) {
    case WM_CLOSE: W.destroyed_by_close = 1; break;
    case WM_QUERYENDSESSION: return 1;
    case WM_SYSKEYDOWN: if ((w & 0xffff) == VK_F4) send(WM_SYSCOMMAND, SC_CLOSE, 0); break;
    case WM_SYSKEYUP: if ((w & 0xffff) == 0x12) send(WM_SYSCOMMAND, SC_KEYMENU, 0); break;
    case WM_SYSCOMMAND:
      if ((w & 0xfff0) == SC_CLOSE) send(WM_CLOSE, 0, 0);
      if ((w & 0xfff0) == SC_KEYMENU) W.key_menu = 1;
      break;
    case WM_NCLBUTTONDOWN: if (W.modal) { void (*f)(void) = W.modal; W.modal = NULL; f(); } break;
    case WM_GETMINMAXINFO: case WM_DPICHANGED: abort();
    default: break;
  }
  return l == 0x1234567890abcdefLL ? l : 0;
}
BOOL PostMessageW(HWND h, UINT m, WPARAM w, LPARAM l) {
  if (h != WIN || l) abort();
  if (W.post_fails > 0) { W.post_fails--; W.posts_refused++; return 0; }
  post(m, w, l);
  return 1;
}
UINT_PTR SetTimer(HWND h, UINT_PTR id, UINT ms, void *f) {
  int i, k = -1;
  if (h != WIN || f || ms < USER_TIMER_MINIMUM) abort();
  for (i = 0; i < 8; i++) if (W.timer[i].on && W.timer[i].id == id) k = i;
  for (i = 0; k < 0 && i < 8; i++) if (!W.timer[i].on) k = i;
  if (k < 0) abort();
  W.timer[k].id = id; W.timer[k].on = 1;
  W.timers_set++;
  return id;
}
BOOL KillTimer(HWND h, UINT_PTR id) {
  int i;
  if (h != WIN) abort();
  for (i = 0; i < 8; i++) if (W.timer[i].on && W.timer[i].id == id) { W.timer[i].on = 0; return 1; }
  return 0;
}
BOOL ValidateRect(HWND h, const RECT *r) { if (h != WIN || r) abort(); W.paint = 0; return 1; }
BOOL GetClientRect(HWND h, RECT *r) { if (h != WIN || !W.alive) return 0; *r = (RECT){0, 0, W.cw, W.ch}; return 1; }
BOOL ClientToScreen(HWND h, POINT *p) { if (h != WIN) return 0; p->x += W.ox; p->y += W.oy; return 1; }
HWND GetFocus(void) { return W.focus; }
HWND GetCapture(void) { return W.capture; }
HWND SetCapture(HWND h) { HWND o = W.capture; W.capture = h; return o; }
BOOL ReleaseCapture(void) { lose_capture(); return 1; }
short GetKeyState(int k) { return W.keys[k & 255]; }
BOOL GetPointerType(UINT32 id, DWORD *t) { (void)id; if (W.type_ok) *t = W.type; return W.type_ok; }
BOOL GetPointerPenInfo(UINT32 id, POINTER_PEN_INFO *p) { (void)id; if (W.info_ok) { *p = W.hist[0]; p->pointerInfo.historyCount = (UINT32)W.hist_n; } return W.info_ok; }
BOOL GetPointerPenInfoHistory(UINT32 id, UINT32 *n, POINTER_PEN_INFO *p) {
  UINT32 k = (UINT32)W.hist_n < *n ? (UINT32)W.hist_n : *n;
  (void)id;
  W.hist_calls++;
  if (!W.hist_ok) return 0;
  memcpy(p, W.hist, k * sizeof *p);
  *n = (UINT32)W.hist_n;   /* Windows toplam sayiyi yazar: dizinin aldigindan buyuk olabilir */
  return 1;
}

/* ------------------------------------------------------------------ senaryolar */
static void *g_drv;
static double g_clk = 1.0;
static void clear(void) { g_len = 0; g_out[0] = 0; }
static int drain(void) { g_clk += 0.01; return drv_drain(g_drv, g_clk); }
static void expect(const char *name, const char *want) {
  clear();
  drain();
  check(strcmp(g_out, want) == 0, "%s", name);
  if (strcmp(g_out, want) != 0) printf("     beklenen: %s\n     cikan:    %.2000s\n", want, g_out);
}
static void *unwrap(void *cell) { void *d = NULL; if (cell) { d = *(void **)cell; free(cell); } return d; }
static void reset(void) { memset(&W, 0, sizeof W); W.dpi = 96; W.ox = 100; W.oy = 50; W.now = 1000; W.type = PT_PEN; g_log[0] = 0; }
static void boot(void) {
  reset();
  g_drv = unwrap(drv_open(800, 600));
  if (!g_drv) abort();
  drain();
  clear();
}
static void quit(void) { drv_close(g_drv); g_drv = NULL; check(!W.alive && !W.class_live, "kapanis: pencere ve sinif birakildi"); }

static void t_open(void) {
  reset();
  g_drv = unwrap(drv_open(800, 600));
  check(g_drv && W.cw == 800 && W.ch == 600 && W.shown, "acilis: istemci alani 800x600");
  check(drv_q == 4 && drv_verdict == 0, "olcek: 96 dpi -> q 4");
  expect("ilk okuma: boyut ve cizim", "configure 800 600;expose;");
  expect("bos kuyruk", "");
  ask_min();
  check(W.min_w == 450 + 16 && W.min_h == 350 + 39, "en kucuk boyut (96 dpi): %d %d", W.min_w, W.min_h);
  check(send(WM_ERASEBKGND, 0, 0) == 1, "arka plan silinmez");
  check(send(0x0400, 0, 0x1234567890abcdefLL) == 0x1234567890abcdefLL, "LPARAM DefWindowProcW'ye 64 bit olarak ayni gider");
  check(send(WM_TABLET_QUERYSYSTEMGESTURESTATUS, 0, 0) == 0x00010019, "kalemde basili tutma ve firlatma kapali");
  check(g_log[0] == 0, "gunluk bos");
  quit();

  reset();
  W.dpi = 192;
  g_drv = unwrap(drv_open(800, 600));
  ask_min();
  check(drv_q == 8 && W.min_w == 700 + 32 && W.min_h == 350 + 78, "192 dpi: q 8, en kucuk boyut %d %d", W.min_w, W.min_h);
  drain(); clear();
  {
    RECT r = {300, 200, 300 + 1000, 200 + 700};
    W.dpi = 96;
    send(WM_DPICHANGED, hilo(96, 96), (LPARAM)(intptr_t)&r);
    expect("WM_DPICHANGED: onerilen dikdortgen, olcek ayni", "configure 984 661;expose;");
    check(W.ox == 308 && W.oy == 231, "WM_DPICHANGED: yer");
    r = (RECT){0, 0, -5, 10};
    send(WM_DPICHANGED, 0, (LPARAM)(intptr_t)&r);
    expect("WM_DPICHANGED: bozuk dikdortgen uygulanmaz", "");
  }
  quit();

  reset(); W.dpi = 0;
  g_drv = unwrap(drv_open(800, 600));
  check(g_drv && drv_q == 4 && drv_verdict == 1, "olcek okunamadi: q 4, ScaleMissing");
  quit();
  reset(); W.dpi = 1200;
  g_drv = unwrap(drv_open(800, 600));
  check(g_drv && drv_q == 4 && drv_verdict == 2, "olcek aralik disi: q 4, ScaleOutOfRange");
  quit();

  reset(); W.dpi_fail = 1;
  g_drv = unwrap(drv_open(800, 600));
  check(g_drv && !g_log[0], "DPI: ekran basina kip yoksa sistem kipi");
  quit();
  /* Gunluk satirlari (tests/log_inventory.txt): her neden bir kez uretilir. */
  reset(); W.dpi_fail = 2; W.setpos_fail = 1; W.rect_fail = 1; W.title_fail = 1;
  g_drv = unwrap(drv_open(800, 600));
  check(g_drv && W.alive, "uyarilar pencereyi engellemez");
  check(strstr(g_log, "\"event\":\"win32_dpi\"") && strstr(g_log, "\"reason\":\"awareness_not_set\""), "(g1) DPI kipi kurulamadi");
  check(strstr(g_log, "\"event\":\"win32_title\"") && strstr(g_log, "\"reason\":\"not_converted\""), "(g2) baslik cevrilemedi: bos baslik");
  check(strstr(g_log, "\"event\":\"win32_size\"") && strstr(g_log, "\"reason\":\"set_window_pos\""), "(g3) boyut duzeltilemedi");
  g_log[0] = 0; W.destroy_fail = 1;
  drv_close(g_drv); g_drv = NULL;
  check(strstr(g_log, "\"event\":\"win32_destroy\"") && strstr(g_log, "\"reason\":\"destroy_window\""), "(g4) DestroyWindow basarisiz");
  check(strstr(g_log, "\"event\":\"win32_class\"") && strstr(g_log, "\"reason\":\"unregister_class\""), "(g5) UnregisterClassW basarisiz");
  reset(); W.create_fail = 1;
  check(!unwrap(drv_open(800, 600)) && strstr(g_log, "\"reason\":\"create_window\"") && !W.class_live, "(g6) CreateWindowExW basarisiz: temiz ret");
  reset(); W.class_fail = 1;
  check(!unwrap(drv_open(800, 600)) && strstr(g_log, "\"reason\":\"register_class\""), "(g7) RegisterClassExW basarisiz: temiz ret");
}

static void t_mouse(void) {
  boot();
  post(WM_MOUSEMOVE, 0, xy(10, 20)); W.now = 1010;
  post(WM_LBUTTONDOWN, MK_LBUTTON, xy(10, 20)); W.now = 1020;
  post(WM_MOUSEMOVE, MK_LBUTTON, xy(11, 21)); W.now = 1030;
  post(WM_LBUTTONUP, 0, xy(12, 22));
  expect("vurus", "move 10 20 none 1000;pen nib 0.800;press L 10 20 1010;move 11 21 L 1020;release L 12 22 1030;");
  check(W.capture == NULL, "birakmada yakalama birakildi");
  post(WM_LBUTTONDOWN, MK_LBUTTON, xy(1, 1));
  drain(); clear();
  check(W.capture == WIN, "basmada yakalama alindi");
  post(WM_RBUTTONDOWN, MK_LBUTTON | MK_RBUTTON, xy(1, 1));
  post(WM_LBUTTONUP, MK_RBUTTON, xy(1, 1));
  expect("iki tus: ilki birakildi", "pen nib 0.800;press R 1 1 1030;release L 1 1 1030;");
  check(W.capture == WIN, "ikinci tus basiliyken yakalama surer");
  post(WM_RBUTTONUP, 0, xy(-5, -7));
  expect("pencere disinda birakma: eksi konum", "release R -5 -7 1030;");
  check(!W.capture, "son tusla yakalama birakildi");
  post(WM_MOUSEMOVE, 0, xy(-5, -7));
  expect("imlec oynamadan gelen hareket yazilmaz", "");
  post(WM_MOUSEMOVE, 0, xy(-32768, 32767));
  expect("konum sinirlari", "move -32768 32767 none 1030;");
  post(WM_MBUTTONDOWN, MK_MBUTTON, xy(3, 3)); post(WM_MBUTTONUP, 0, xy(3, 3));
  expect("orta tus", "pen nib 0.800;press M 3 3 1030;release M 3 3 1030;");
  post(WM_XBUTTONDOWN, hilo(1, 0x20), xy(3, 3)); post(WM_XBUTTONUP, hilo(1, 0), xy(3, 3));
  expect("basparmak tusu: BtnNone", "pen nib 0.800;press none 3 3 1030;release none 3 3 1030;");
  check(!W.capture, "basparmak tusu yakalamaz");
  post(WM_LBUTTONUP, 0, xy(3, 3));
  expect("basilmamis tusun birakmasi yazilmaz", "");

  /* kaybolan birakma */
  post(WM_LBUTTONDOWN, MK_LBUTTON, xy(4, 4)); drain(); clear();
  post(WM_MOUSEMOVE, 0, xy(6, 6));
  expect("birakmasi kaybolan tus harekette birakilir", "release L 4 4 1030;move 6 6 none 1030;");
  check(!W.capture, "yakalama da birakildi");
  post(WM_LBUTTONDOWN, MK_LBUTTON, xy(4, 4)); post(WM_LBUTTONDOWN, MK_LBUTTON, xy(5, 5));
  expect("ikinci basma: once eksik birakma", "pen nib 0.800;press L 4 4 1030;release L 4 4 1030;pen nib 0.800;press L 5 5 1030;");
  lose_capture();
  expect("yakalama kayboldu: tus birakilir", "release L 5 5 1030;");
  post(WM_LBUTTONUP, 0, xy(9, 9));
  expect("sonradan gelen birakma yazilmaz", "");
  quit();
}

static void t_wheel(void) {
  boot();
  post(WM_MOUSEWHEEL, hilo(120, 0), xy(110, 70));
  expect("tekerlek yukari: ekran -> istemci", "press up 10 20 1000;release up 10 20 1000;");
  post(WM_MOUSEWHEEL, hilo(-240, 0), xy(110, 70));
  expect("tekerlek asagi, iki centik", "press down 10 20 1000;release down 10 20 1000;press down 10 20 1000;release down 10 20 1000;");
  post(WM_MOUSEWHEEL, hilo(50, 0), xy(110, 70)); post(WM_MOUSEWHEEL, hilo(50, 0), xy(110, 70));
  expect("hassas tekerlek: birikir", "");
  post(WM_MOUSEWHEEL, hilo(50, 0), xy(110, 70));
  expect("hassas tekerlek: 150 = bir centik, 30 kalir", "press up 10 20 1000;release up 10 20 1000;");
  post(WM_MOUSEWHEEL, hilo(90, 0), xy(110, 70));
  expect("hassas tekerlek: kalan kaybolmadi", "press up 10 20 1000;release up 10 20 1000;");
  post(WM_MOUSEWHEEL, hilo(100, 0), xy(110, 70)); post(WM_MOUSEWHEEL, hilo(-30, 0), xy(110, 70)); post(WM_MOUSEWHEEL, hilo(-90, 0), xy(110, 70));
  expect("yon degisince artik sifirlanir", "press down 10 20 1000;release down 10 20 1000;");
  W.ox = 2000000000;
  post(WM_MOUSEWHEEL, hilo(120, 0), xy(110, 70));
  expect("aralik disi pencere yeri: ret", "range;");
  W.ox = 0;
  post(WM_MOUSEWHEEL, hilo(-32768, 0), xy(0, 50));
  clear(); drain();
  { int n = 0; const char *p = g_out; while ((p = strstr(p, "press down"))) { n++; p++; } check(n == 273, "en buyuk adim: %d centik", n); }
  quit();
}

static LPARAM klp(int repeat, int up) { return (LPARAM)(uint32_t)(1u | (repeat ? 1u << 30 : 0u) | (up ? 3u << 30 : 0u)); }
static void tap(int vk) { post(WM_KEYDOWN, (WPARAM)vk, klp(0, 0)); post(WM_KEYUP, (WPARAM)vk, klp(1, 1)); }
static void t_keys(void) {
  boot();
  tap(VK_ESCAPE); expect("Escape", "key+ escape 0 1000;key- escape 0 1000;");
  tap('7'); tap('A'); tap('F'); tap('G');
  expect("hex karakterleri", "key+ other 55 1000;key- other 55 1000;key+ other 97 1000;key- other 97 1000;key+ other 102 1000;key- other 102 1000;"
                             "key+ other 0 1000;key- other 0 1000;");
  tap(VK_NUMPAD0); tap(VK_NUMPAD9); tap(VK_BACK); tap(VK_RETURN);
  expect("sayi takimi, geri, enter", "key+ other 48 1000;key- other 48 1000;key+ other 57 1000;key- other 57 1000;key+ other 8 1000;key- other 8 1000;"
                                     "key+ other 13 1000;key- other 13 1000;");
  W.keys[VK_LCONTROL] = (short)0x8000;
  post(WM_KEYDOWN, 'Z', klp(0, 0)); expect("Ctrl+Z", "key+ undo 0 1000;");
  W.keys[VK_SHIFT] = (short)0x8001;
  post(WM_KEYDOWN, 'Z', klp(0, 0)); expect("Ctrl+Shift+Z", "key+ redo 0 1000;");
  W.keys[VK_SHIFT] = 1;
  W.keys[VK_RMENU] = (short)0x8000;
  post(WM_KEYDOWN, 'Z', klp(0, 0)); expect("AltGr+Z geri al degildir", "key+ other 0 1000;");
  W.keys[VK_LCONTROL] = 0; W.keys[VK_RCONTROL] = (short)0x8000;
  post(WM_KEYDOWN, 'Z', klp(0, 0)); expect("sag Ctrl+Z", "key+ undo 0 1000;");
  memset(W.keys, 0, sizeof W.keys);

  post(WM_KEYDOWN, VK_SPACE, klp(0, 0)); W.now = 1500; post(WM_KEYDOWN, VK_SPACE, klp(1, 0)); W.now = 1530; post(WM_KEYDOWN, VK_SPACE, klp(1, 0));
  W.now = 1560; post(WM_KEYUP, VK_SPACE, klp(1, 1));
  expect("otomatik tekrar X11 cifti verir, gercek birakma tektir",
         "key+ space 0 1000;key- space 0 1500 =;key+ space 0 1500;key- space 0 1530 =;key+ space 0 1530;key- space 0 1560;");

  post(WM_SYSKEYDOWN, 0x12, 0); post(WM_SYSKEYUP, 0x12, 0); post(WM_SYSKEYDOWN, 0x79 /* F10 */, 0);
  drain();
  check(!W.key_menu, "Alt ve F10 menu dongusune girmez");
  send(WM_SYSCOMMAND, SC_KEYMENU | 3, ' ');
  check(!W.key_menu, "SC_KEYMENU'nun dusuk dort biti yok sayilir");
  clear();
  post(WM_SYSKEYDOWN, VK_F4, 0);
  expect("Alt+F4 kapatma istegidir", "key+ other 0 1560;close;");
  check(!W.destroyed_by_close && W.alive, "pencere yok edilmez");
  quit();
}

static void hidden(void) { resized(0, 0); }
static void grow(void) { resized(1000, 700); }
static void lose_focus(void) { W.focus = NULL; send(WM_KILLFOCUS, 0, 0); }
static void flash_focus(void) { lose_focus(); W.focus = WIN; }
static void modal_resize(void) { resized(900, 650); modal_turn(); resized(920, 660); modal_turn(); }
static void modal_close(void) { send(WM_CLOSE, 0, 0); modal_turn(); modal_turn(); modal_turn(); }
static void modal_blur(void) { W.capture = NULL; flash_focus(); modal_turn(); }
static void t_window(void) {
  boot();
  W.in_peek = grow; expect("boyut", "configure 1000 700;expose;");
  resized(1000, 700); W.paint = 0; expect("ayni boyut yazilmaz", "");
  W.in_peek = hidden; W.paint = 0; expect("simge durumu: boyut degismez", "expose;");
  W.in_peek = grow; expect("geri gelis: ayni boyut", "expose;");
  W.cw = 70000; expect("aralik disi boyut bir kez", "range;");
  expect("aralik disi boyut yinelenmez", "");
  W.cw = 1000; expect("duzelen boyut ayniysa sessiz", "");

  post(WM_LBUTTONDOWN, MK_LBUTTON, xy(4, 4)); drain(); clear();
  W.capture = NULL; W.in_peek = lose_focus;
  expect("odak kaybi: tek FocusOut, tus birakilir", "focus_out;release L 4 4 1000;");
  W.focus = WIN; expect("odak donusu olay yazmaz", "");
  W.in_peek = flash_focus; expect("arada kaybolup donen odak haberle bilinir", "focus_out;");

  send(WM_CLOSE, 0, 0); expect("WM_CLOSE", "close;");
  check(!W.destroyed_by_close && W.alive, "WM_CLOSE pencereyi yok etmez");
  W.quit = 1; expect("WM_QUIT", "close;");
  check(send(WM_QUERYENDSESSION, 0, 0) == 1, "oturumun kapanmasina izin verilir");
  expect("oturum kapanabilir: ayarlar yazilir, program surer", "save;");
  send(WM_QUERYENDSESSION, 0, 0); W.peeks = 0;
  expect("kayit istegi", "save;");
  check(W.peeks == 1, "kayit isteginden sonra ayarlar yazilmadan kuyruga bakilmaz: %d bakis", W.peeks);
  send(WM_QUERYENDSESSION, 0, 0); send(WM_ENDSESSION, 1, 0);
  expect("hemen gelen oturum kapanisi: once kayit", "save;");
  expect("sonra kapatma", "close;");
  W.post_fails = 1; send(WM_QUERYENDSESSION, 0, 0); expect("dolu ileti kuyrugu: kayit istegi zamanlayiciyla gelir", "save;");
  send(WM_ENDSESSION, 0, 0); expect("oturum kapanisi vazgecildi", "");
  send(WM_ENDSESSION, 1, 0); expect("oturum kapaniyor", "close;");
  queue((HWND)&g_total, WM_LBUTTONDOWN, 1, 0); expect("baska pencerenin iletisi yazilmaz", "");

  W.modal = modal_resize; post(WM_NCLBUTTONDOWN, 17, 0);
  expect("kipli boyutlandirma: son boyut, cizim zamanlayiciyla", "configure 920 660;expose;");
  check(W.timers_set > 0, "haber zamanlayiciya donustu");
  { int i, on = 0; for (i = 0; i < 8; i++) on += W.timer[i].on != 0; check(on == 0, "zamanlayici durduruldu"); }
  W.modal = modal_close; post(WM_NCLBUTTONDOWN, 17, 0);
  expect("kipli dongude kapatma kaybolmaz ve yinelenmez", "close;");
  W.modal = modal_blur; post(WM_LBUTTONDOWN, MK_LBUTTON, xy(8, 8)); post(WM_NCLBUTTONDOWN, 2, 0);
  expect("kipli dongude odak ve yakalama kaybi", "pen nib 0.800;press L 8 8 1000;release L 8 8 1000;focus_out;");
  W.posts_refused = 0; W.post_fails = 1; send(WM_CLOSE, 0, 0);
  check(W.posts_refused == 1, "PostMessageW reddetti");
  expect("dolu ileti kuyrugu: haber zamanlayiciyla gelir", "close;");
  post(WM_TIMER, 77, 0); expect("yabanci zamanlayici", "");
  quit();
}

/* ------------------------------------------------------------------ kalem */
static POINTER_PEN_INFO pen(int x, int y, UINT32 flags, UINT32 pf, UINT32 mask, UINT32 pr, DWORD t) {
  POINTER_PEN_INFO p;
  memset(&p, 0, sizeof p);
  p.pointerInfo.ptPixelLocation.x = x; p.pointerInfo.ptPixelLocation.y = y; p.pointerInfo.pointerFlags = flags; p.pointerInfo.dwTime = t;
  p.penFlags = pf; p.penMask = mask; p.pressure = pr;
  return p;
}
static void ink(UINT m, POINTER_PEN_INFO p, int id, int msgflags) {
  W.type_ok = W.info_ok = W.hist_ok = 1; W.hist_n = 1; W.hist[0] = p;
  post(m, hilo(msgflags, id), xy((int)p.pointerInfo.ptPixelLocation.x, (int)p.pointerInfo.ptPixelLocation.y));
}
#define TOUCHING POINTER_FLAG_INCONTACT
#define P PEN_MASK_PRESSURE
static void t_pen(void) {
  int i;
  boot();
  ink(WM_POINTERUPDATE, pen(110, 70, 2, 0, P, 0, 1), 7, 2);
  expect("kalem havada", "pen nib 0.010;move 10 20 none 1;");
  ink(WM_POINTERDOWN, pen(110, 70, 2 | TOUCHING, 0, P, 512, 2), 7, 6);
  expect("kalem degdi", "pen nib 0.500;press L 10 20 2;");
  ink(WM_POINTERUPDATE, pen(111, 71, 2 | TOUCHING, 0, P, 1024, 3), 7, 6);
  expect("kalem cizgi, tam basinc", "pen nib 1.000;move 11 21 none 3;");
  ink(WM_POINTERUPDATE, pen(111, 71, 2 | TOUCHING, 0, P, 1023, 4), 7, 6);
  expect("yalniz basinc degisti", "pen nib 0.999;");
  ink(WM_POINTERUP, pen(111, 71, 2, 0, P, 0, 5), 7, 2);
  expect("kalem kalkti", "pen nib 0.010;release L 11 21 5;");
  check(!W.capture, "kalem fare yakalamasini kullanmaz");
  ink(WM_POINTERDOWN, pen(111, 71, 2 | TOUCHING, 0, P, 3, 6), 7, 6);
  expect("dokunus basinci en az 0.05", "pen nib 0.050;press L 11 21 6;");
  ink(WM_POINTERUPDATE, pen(111, 71, 2 | TOUCHING, 0, P, 3, 7), 7, 6);
  expect("suren vurusta 0.05 siniri yok (input.dats en az 0.01 verir)", "pen nib 0.010;");
  ink(WM_POINTERUPDATE, pen(111, 71, 2 | TOUCHING, 0, P, 4000000000u, 7), 7, 6);
  expect("olcek ustu basinc tamdir", "pen nib 1.000;");
  ink(WM_POINTERUP, pen(111, 71, 2, 0, P, 0, 8), 7, 2); drain(); clear();

  ink(WM_POINTERDOWN, pen(110, 70, TOUCHING, PEN_FLAG_ERASER, P, 512, 9), 7, 6);
  expect("silgi ucu", "pen eraser 0.500;move 10 20 none 9;press L 10 20 9;");
  ink(WM_POINTERUP, pen(110, 70, 0, PEN_FLAG_INVERTED, P, 0, 10), 7, 0);
  expect("ters kalem", "pen eraser 0.010;release L 10 20 10;");
  post(WM_LBUTTONDOWN, MK_LBUTTON, xy(10, 20)); post(WM_LBUTTONUP, 0, xy(10, 20));
  expect("kalemden sonra fare: silgi ve basinc gecmez", "pen nib 0.800;press L 10 20 1000;release L 10 20 1000;");

  ink(WM_POINTERUPDATE, pen(110, 70, 2, PEN_FLAG_BARREL, P, 0, 11), 7, 2);
  expect("govde dugmesi orta tustur", "pen nib 0.010;press M 10 20 11;");
  ink(WM_POINTERUPDATE, pen(110, 70, 2, 0, P, 0, 12), 7, 2);
  expect("govde dugmesi birakildi", "pen nib 0.010;release M 10 20 12;");
  ink(WM_POINTERDOWN, pen(110, 70, TOUCHING, 0, 0, 0, 13), 7, 6);
  expect("basincsiz kalem: varsayilan basinc", "pen nib 0.800;press L 10 20 13;");
  ink(WM_POINTERUP, pen(110, 70, 0, 0, 0, 0, 14), 7, 0); drain(); clear();

  /* gecmis: Windows en yenisi basta verir */
  ink(WM_POINTERUPDATE, pen(113, 73, TOUCHING, 0, P, 300, 23), 7, 6);
  W.hist_n = 3; W.hist[1] = pen(112, 72, TOUCHING, 0, P, 200, 22); W.hist[2] = pen(111, 71, 2, 0, P, 0, 21);
  expect("birlesmis ornekler zaman sirasiyla", "pen nib 0.010;move 11 21 none 21;pen nib 0.195;move 12 22 none 22;press L 12 22 22;pen nib 0.293;move 13 23 none 23;");
  check(W.hist_calls == 1, "gecmis yalniz birden cok ornekte okunur");
  ink(WM_POINTERUPDATE, pen(114, 74, TOUCHING, 0, P, 300, 24), 7, 6); W.hist_n = 3; W.hist_ok = 0;
  expect("gecmis okunamadi: iletinin ornegi", "pen nib 0.293;move 14 24 none 24;");
  for (i = 0; i < 128; i++) W.hist[i] = pen(200 - i, 100, TOUCHING, 0, P, 300, (DWORD)(400 - i));
  ink(WM_POINTERUPDATE, W.hist[0], 7, 6); W.hist_n = 100;
  clear(); drain();
  { int n = 0; const char *p = g_out; while ((p = strstr(p, "move"))) { n++; p++; } check(n == 64 && strstr(g_out, "move 100 50 none 400"), "100 ornekten en yeni 64'u (%d)", n); }

  /* kayiplar */
  send(WM_POINTERCAPTURECHANGED, hilo(0, 7), 0);
  expect("kalem yakalamasi kayboldu: uc kalkar", "release L 100 50 400;");
  ink(WM_POINTERDOWN, pen(110, 70, TOUCHING, 0, P, 512, 500), 7, 6); drain(); clear();
  send(WM_POINTERLEAVE, hilo(0, 99), 0); expect("baska isaretcinin ayrilisi", "");
  send(WM_POINTERLEAVE, hilo(0, 7), 0); expect("menzilden cikis: uc kalkar", "release L 10 20 500;");
  ink(WM_POINTERDOWN, pen(110, 70, TOUCHING, 0, P, 512, 501), 7, 6); drain(); clear();
  ink(WM_POINTERUPDATE, pen(110, 70, 2, 0, P, 0, 502), 7, 2);
  expect("birakma iletisi kayboldu: sonraki ornek duzeltir", "pen nib 0.010;release L 10 20 502;");
  ink(WM_POINTERDOWN, pen(110, 70, TOUCHING, 0, P, 512, 503), 7, 6); drain(); clear();
  ink(WM_POINTERDOWN, pen(120, 80, TOUCHING, 0, P, 512, 504), 8, 6);
  expect("yeni kalem: eskisinin ucu birakilir", "release L 10 20 503;pen nib 0.500;move 20 30 none 504;press L 20 30 504;");

  /* bilgi okunamiyor: sozcukler (GetPointerPenInfo basarisiz) */
  W.now = 505; ink(WM_POINTERUPDATE, pen(121, 81, 0, 0, 0, 0, 0), 8, POINTER_MESSAGE_FLAG_INCONTACT); W.info_ok = 0;
  expect("GetPointerPenInfo basarisiz: sozcuklerden konum ve temas", "pen nib 0.800;move 21 31 none 505;");
  ink(WM_POINTERUP, pen(121, 81, 0, 0, 0, 0, 0), 8, 0); W.info_ok = 0; W.type_ok = 0;
  expect("tur de okunamiyor: basili kalemin birakmasi kaybolmaz", "pen nib 0.800;release L 21 31 505;");
  ink(WM_POINTERDOWN, pen(2000000000, 70, TOUCHING, 0, P, 512, 506), 8, 6);
  expect("aralik disi konum: ret, son konumda basma", "pen nib 0.500;range;press L 21 31 506;");
  ink(WM_POINTERUP, pen(121, 81, 0, 0, P, 0, 507), 8, 0); drain(); clear();

  W.dispatched_touch = 0;
  ink(WM_POINTERDOWN, pen(110, 70, TOUCHING, 0, 0, 0, 508), 9, 6); W.type = PT_TOUCH;
  expect("dokunma: olay yok, Windows'a birakilir", "");
  check(W.dispatched_touch == 1, "dokunma DefWindowProcW'ye gitti");
  quit();
}

/* ------------------------------------------------------------------ yuk */
static void t_load(void) {
  int i, n = 0, turns = 0, moves = 0;
  const char *p;
  boot();
  for (i = 0; i < 5000; i++) post(WM_MOUSEMOVE, 0, xy(i, 7));
  clear();
  while (turns < 10) { int k = drain(); turns++; n += k; if (!k) break; }
  for (p = g_out; (p = strstr(p, "move")); p++) moves++;
  check(moves == 5000 && n == 5000, "5000 hareket: hicbiri dusmedi (%d olay, %d tur)", moves, turns);
  for (i = 0; i < 40; i++) post(WM_MOUSEWHEEL, hilo(32767, 0), xy(110, 70));
  clear(); turns = 0; n = 0;
  while (turns < 50) { int k = drain(); turns++; n += k; check(k <= 2048, "kuyruk siniri %d", k); if (!k) break; }
  /* 40 * 32767 = 1310680 = 10922 * 120 + 40 */
  check(n == 2 * 10922, "kuyrugu asan tekerlek: butun centikler (%d olay)", n);
  quit();
}

/* Rastgele iletiler: her basma tek birakmayla eslesir, surec durmaz. */
static uint32_t g_rng = 12345;
static uint32_t rnd(void) { g_rng ^= g_rng << 13; g_rng ^= g_rng >> 17; g_rng ^= g_rng << 5; return g_rng; }
static void t_fuzz(void) {
  static const UINT M[] = {WM_MOUSEMOVE, WM_LBUTTONDOWN, WM_LBUTTONUP, WM_RBUTTONDOWN, WM_RBUTTONUP, WM_MBUTTONDOWN, WM_MBUTTONUP, WM_MOUSEWHEEL,
    WM_XBUTTONDOWN, WM_XBUTTONUP, WM_KEYDOWN, WM_KEYUP, WM_SYSKEYDOWN, WM_SYSKEYUP, WM_POINTERUPDATE, WM_POINTERDOWN, WM_POINTERUP, WM_TIMER,
    WM_APP + 1, WM_APP + 2, WM_APP + 3, WM_APP + 4, WM_KILLFOCUS, WM_CLOSE, WM_ENDSESSION, WM_SYSCOMMAND, WM_POINTERLEAVE, 0x0400, 0xC123};
  int round, i, bad = 0;
  boot();
  for (round = 0; round < 3000; round++) {
    int k = (int)(rnd() % 12);
    for (i = 0; i < k; i++) {
      UINT m = M[rnd() % (sizeof M / sizeof M[0])];
      WPARAM w = ((WPARAM)rnd() << 32) | rnd();
      LPARAM l = (LPARAM)(((uint64_t)rnd() << 32) | rnd());
      W.now += rnd() % 50;
      if (rnd() % 3) { w &= 0x001f0013; l &= 0x03ff03ff; }
      if (rnd() % 4) post(m, w, l); else send(m, w, l);
    }
    W.type_ok = rnd() % 4 != 0; W.type = 1 + rnd() % 4; W.info_ok = rnd() % 4 != 0; W.hist_ok = rnd() % 2; W.hist_n = 1 + (int)(rnd() % 100);
    for (i = 0; i < 100; i++) W.hist[i] = pen((int)rnd(), (int)(rnd() % 2000), rnd(), rnd(), rnd(), rnd(), rnd());
    W.focus = rnd() % 3 ? WIN : NULL;
    if (rnd() % 5 == 0) W.capture = NULL;
    if (rnd() % 5 == 0) { W.cw = (int)rnd() % 5000; W.ch = (int)rnd() % 5000; }
    drain();
    if (g_len > sizeof g_out / 2 || round == 2999) {
      static const char T[] = "LMR";
      const char *p = g_out;
      (void)T;
      for (; *p; p = strchr(p, ';') + 1) if (!strncmp(p, "configure 0", 11)) bad++;
      clear();
    }
  }
  check(!bad, "rastgele iletiler: 3000 tur, tanimsiz davranis yok");
  /* Hepsi birakilir: yakalama yok, kalem uzakta. */
  W.head = W.tail = 0; memset(W.timer, 0, sizeof W.timer); W.capture = NULL; W.focus = WIN; W.cw = 800; W.ch = 600; W.paint = 0; W.quit = 0;
  for (i = 0; i < 65536; i++) { post(WM_APP + 4, (WPARAM)i, 0); if (i % 4000 == 3999) drain(); }
  drain(); clear();
  post(WM_MOUSEMOVE, 0, xy(1, 1)); post(WM_MOUSEMOVE, 0, xy(2, 1));
  drain();
  check(strstr(g_out, "release") == NULL && strstr(g_out, "move 2 1 none") != NULL, "rastgele iletiler: basili tus kalmadi");
  quit();
}

int main(void) {
  drv_dynload();
  t_open();
  t_mouse();
  t_wheel();
  t_keys();
  t_window();
  t_pen();
  t_load();
  t_fuzz();
  printf("win32_harness: total=%d fail=%d\n", g_total, g_fail);
  return g_fail ? 1 : 0;
}
