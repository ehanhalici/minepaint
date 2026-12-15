/* tests/proofs/x11_window.c: window/window.dats pencere kurulumunun Xlib'e gecirdigi ISARETCILI argumanlar (eski event.cats
   adaptorlerinin mp_x_create_window / mp_x_create_colormap / mp_swa_set / mp_hints_set_min karsiliklari), patsopt'un
   URETTIGI C uzerinde (window_window_dats.c; x11/xlib_copy.dats, sys/ret.dats ayri birimler). Hedefler window.dats'in yerel
   islevleridir: create_window_with_hints (XCreateColormap, XCreateWindow, XMapWindow, XStoreName; boyut ipucu YOK),
   app_set_min_width (XSetWMNormalHints; olcek okununca, S9), setup_wm_protocols (XInternAtom, XSetWMProtocols),
   vis_choose (glXChooseVisual), init_cursor.
   GUVENILEN TABAN: Xlib/GLX, C sembol duzeyinde BELGELENMIS sozlesmeleriyle modellenir. Ornegin XCreateWindow yalniz
   valuemask'taki alanlari okur (burada: maske yalniz CWColormap | CWEventMask iken swa'nin o iki alani okunur); atoms dizisi
   n eleman okunabilir; glXChooseVisual attrib listesi 0 ile biter ve her anahtar belgelenmis bir GLX anahtaridir.
   Her model on kosulu IDDIA eder (ATS'in verdigi argumanin dogrulugu ispatlanan seydir), sonucu belirlenimsiz birakir.
   Karsilastirma degerleri (olay maskesi, ipucu alanlari, GLX listesi) ATS kaynagindan bagimsiz, burada ayrica yazilmistir. */
#include "proof.h"

#define DPY_OK(d) MP_CHECK((d) != NULL, "Xlib: Display NULL degil")

static int g_logs, g_proto_ret;
void log_error(void *msg) { MP_CHECK(msg != NULL, "log_error: mesaj NULL degil"); g_logs++; }

static Colormap g_cmap;
static void *g_vi_visual;
static int g_vi_depth;
static Window g_root, g_win, g_created;
static Atom g_atom;
static int g_protocols, g_map, g_store, g_hints, g_cursor_made;
static Cursor g_cursor;
static int g_choose_screen = -1;
static int g_minw; /* app_set_min_width'e verilen en kucuk genislik */

Colormap XCreateColormap(Display *d, Window w, Visual *v, int alloc) {
  DPY_OK(d);
  MP_CHECK(w == g_root, "XCreateColormap: kok pencere");
  MP_CHECK((void *)v == g_vi_visual, "XCreateColormap: visual = XVisualInfo.visual");
  MP_CHECK(alloc == AllocNone, "XCreateColormap: AllocNone");
  g_cmap = nondet_ulong();
  return g_cmap;
}
Window XCreateWindow(Display *d, Window p, int x, int y, unsigned int w, unsigned int h, unsigned int bw, int depth,
                     unsigned int cls, Visual *v, unsigned long mask, XSetWindowAttributes *swa) {
  DPY_OK(d);
  MP_CHECK(p == g_root && x == 0 && y == 0 && bw == 0, "XCreateWindow: ebeveyn kok, konum 0, kenar 0");
  MP_CHECK(w > 0 && h > 0, "XCreateWindow: boyut pozitif");
  MP_CHECK(depth == g_vi_depth && (void *)v == g_vi_visual && cls == InputOutput, "XCreateWindow: derinlik/gorsel/sinif");
  MP_CHECK(mask == (CWColormap | CWEventMask), "XCreateWindow: valuemask yalniz CWColormap | CWEventMask");
  /* Xlib yalniz maskedeki alanlari okur: okunabilir olmali ve degerleri beklenen */
  MP_CHECK(__CPROVER_r_ok(&swa->colormap, sizeof swa->colormap) && __CPROVER_r_ok(&swa->event_mask, sizeof swa->event_mask),
           "XCreateWindow: swa alanlari okunabilir");
  MP_CHECK(swa->colormap == g_cmap, "XCreateWindow: swa.colormap = XCreateColormap sonucu");
  MP_CHECK(swa->event_mask == (ExposureMask | KeyPressMask | KeyReleaseMask | ButtonPressMask | ButtonReleaseMask |
                               PointerMotionMask | StructureNotifyMask | FocusChangeMask),
           "XCreateWindow: swa.event_mask beklenen olay maskesi");
  g_created = nondet_ulong();
  return g_created;
}
/* XSetWMNormalHints: yapinin TUM alanlarini mulke kopyalar: hepsi tanimli (ATS hepsini kurar) ve beklenen degerde. */
void XSetWMNormalHints(Display *d, Window w, XSizeHints *h) {
  DPY_OK(d);
  MP_CHECK(w == g_created, "XSetWMNormalHints: yeni pencere");
  MP_CHECK(__CPROVER_r_ok(h, sizeof *h), "XSetWMNormalHints: ipuclari okunabilir");
  MP_CHECK(h->flags == PMinSize && h->min_width == g_minw && h->min_height == 350, "ipucu: yalniz PMinSize, verilen genislik x 350");
  MP_CHECK(h->x == 0 && h->y == 0 && h->width == 0 && h->height == 0 && h->max_width == 0 && h->max_height == 0 &&
               h->width_inc == 0 && h->height_inc == 0 && h->min_aspect.x == 0 && h->min_aspect.y == 0 &&
               h->max_aspect.x == 0 && h->max_aspect.y == 0 && h->base_width == 0 && h->base_height == 0 &&
               h->win_gravity == 0,
           "ipucu: bayrak disindaki tum alanlar 0 (kopyalanan her alan kurulu)");
  g_hints++;
}
int XMapWindow(Display *d, Window w) { DPY_OK(d); MP_CHECK(w == g_created, "XMapWindow: yeni pencere"); g_map++; return 1; }
int XStoreName(Display *d, Window w, const char *n) {
  DPY_OK(d);
  MP_CHECK(w == g_created, "XStoreName: yeni pencere");
  MP_CHECK(n != NULL, "XStoreName: ad NULL degil");
  int nul = 0;
  for (int i = 0; i < 16; i++) { /* SINIR: ad <= 15 karakter (ATS "MinePaint" sabiti) */
    if (!__CPROVER_r_ok(n + i, 1)) break;
    if (n[i] == 0) { nul = 1; break; }
  }
  MP_CHECK(nul, "XStoreName: NUL ile biten ad (tampon icinde)");
  g_store++;
  return 1;
}
Atom XInternAtom(Display *d, const char *name, Bool only_if_exists) {
  DPY_OK(d);
  MP_CHECK(name != NULL && strcmp(name, "WM_DELETE_WINDOW") == 0 && only_if_exists == 0, "XInternAtom: WM_DELETE_WINDOW, yoksa olustur");
  g_atom = nondet_ulong();
  return g_atom;
}
Status XSetWMProtocols(Display *d, Window w, Atom *atoms, int n) {
  DPY_OK(d);
  MP_CHECK(w == g_win, "XSetWMProtocols: pencere");
  MP_CHECK(n == 1 && __CPROVER_r_ok(atoms, sizeof(Atom) * 1u), "XSetWMProtocols: tek atom, okunabilir dizi");
  MP_CHECK(atoms[0] == g_atom, "XSetWMProtocols: atom = XInternAtom sonucu");
  g_protocols++;
  g_proto_ret = nondet_int();
  return g_proto_ret;
}
/* glXChooseVisual: attrib listesi 0 ile biter (5 int icinde); anahtarlar GLX_RGBA (degersiz), GLX_DEPTH_SIZE (degerli),
   GLX_DOUBLEBUFFER (degersiz). Sonuc NULL ya da XVisualInfo (Xlib ayirir). */
XVisualInfo *glXChooseVisual(Display *d, int screen, int *attrib) {
  DPY_OK(d);
  MP_CHECK(screen == g_choose_screen, "glXChooseVisual: ekran = XDefaultScreen");
  int i = 0, rgba = 0, dbl = 0, depth = 0;
  for (;;) {
    MP_CHECK(i < 5 && __CPROVER_r_ok(&attrib[i], sizeof(int)), "glXChooseVisual: liste 5 int icinde 0 ile biter");
    if (i >= 5) break;
    int k = attrib[i];
    if (k == 0) break;
    if (k == GLX_RGBA) { rgba++; i += 1; }
    else if (k == GLX_DOUBLEBUFFER) { dbl++; i += 1; }
    else if (k == GLX_DEPTH_SIZE) {
      MP_CHECK(i + 1 < 5 && __CPROVER_r_ok(&attrib[i + 1], sizeof(int)), "glXChooseVisual: GLX_DEPTH_SIZE degeri listede");
      if (i + 1 < 5) depth = attrib[i + 1];
      i += 2;
    } else {
      MP_CHECK(0, "glXChooseVisual: bilinmeyen anahtar");
      break;
    }
  }
  MP_CHECK(rgba == 1 && dbl == 1 && depth == 16, "glXChooseVisual: {RGBA, DEPTH_SIZE 16, DOUBLEBUFFER}");
  if (nondet_bool()) return NULL;
  XVisualInfo *v = malloc(sizeof *v);
  __CPROVER_assume(v != NULL);
  return v;
}
Cursor XCreateFontCursor(Display *d, unsigned int shape) {
  DPY_OK(d);
  MP_CHECK(shape == XC_crosshair, "XCreateFontCursor: XC_crosshair");
  g_cursor = nondet_ulong();
  g_cursor_made++;
  return g_cursor;
}
int XDefineCursor(Display *d, Window w, Cursor c) {
  DPY_OK(d);
  MP_CHECK(w == g_win && c == g_cursor, "XDefineCursor: pencere ve yeni imlec");
  return 1;
}

#include "window_window_dats.c"

void p_window_adapters(void) {
  void *d = malloc(1);
  __CPROVER_assume(d != NULL);
  XVisualInfo *vi = malloc(sizeof *vi); /* glXChooseVisual'in verdigi: XVisualInfo (visual, depth Xlib'in) */
  __CPROVER_assume(vi != NULL);
  g_vi_visual = (void *)vi->visual;
  g_vi_depth = vi->depth;
  g_root = nondet_ulong();
  int w = nondet_int(), h = nondet_int();
  MP_ASSUME_TYPE(w > 0 && h > 0); /* create_window_with_hints{w,h:pos} */
  g_win = L_window_window__create_window_with_hints(d, g_root, vi, w, h, "MinePaint");
  MP_CHECK(g_win == g_created, "pencere = XCreateWindow sonucu");
  MP_CHECK(g_hints == 0 && g_map == 1 && g_store == 1, "kurulum: esleme ve ad bir kez, boyut ipucu yok (olcekle yazilir)");
  /* app_set_min_width(xio | app, minw): APP_BOX alanlari (window/app_box.sats sirasi: dpy, win, glc, cursor, wm_delete,
     xi2); uretilen C yalniz dpy ve win'i okur. Ayni yerlesimli yerel yapi kutu isaretcisi olarak verilir. */
  struct { void *dpy; unsigned long win; void *glc; unsigned long cursor, wm_delete; void *xi2; } box =
      {d, g_win, NULL, 0, 0, NULL};
  g_minw = nondet_int();
  app_set_min_width(&box, g_minw);
  MP_CHECK(g_hints == 1, "app_set_min_width: XSetWMNormalHints bir kez");
  unsigned long wm = L_window_window__setup_wm_protocols(d, g_win);
  MP_CHECK(wm == g_atom && g_protocols == 1, "setup_wm_protocols: atom doner, XSetWMProtocols bir kez");
  unsigned long cur = L_window_window__init_cursor(d, g_win);
  MP_CHECK(cur == g_cursor && g_cursor_made == 1, "init_cursor: imleci doner");
  int screen = nondet_int();
  g_choose_screen = screen;
  (void)L_window_window__vis_choose(d, screen);
  MP_CHECK(g_logs == (g_proto_ret == 0 ? 1 : 0), "log: yalniz XSetWMProtocols 0 dondururse tek satir (baska ret yok)");
  MP_END();
}
