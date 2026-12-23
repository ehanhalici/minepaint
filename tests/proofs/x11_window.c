/* tests/proofs/x11_window.c: win_x11/x11_window.dats pencere kurulumunun Xlib'e gecirdigi ISARETCILI argumanlar (eski event.cats
   adaptorlerinin mp_x_create_window / mp_x_create_colormap / mp_swa_set / mp_hints_set_min karsiliklari), patsopt'un
   URETTIGI C uzerinde (win_x11_x11_window_dats.c; win_x11/xlib_copy.dats, sys/ret.dats ayri birimler). Hedefler x11_window.dats'in yerel
   islevleridir: create_window_with_hints (XCreateColormap, XCreateWindow, set_min_size
   XSetWMNormalHints (olcekli genislik, XMapWindow'dan once, S9), XMapWindow, XStoreName), setup_wm_protocols (XInternAtom, XSetWMProtocols),
   init_cursor. GLX gorsel listesi: gfx_gl_win.c.
   GUVENILEN TABAN: Xlib/GLX, C sembol duzeyinde BELGELENMIS sozlesmeleriyle modellenir. Ornegin XCreateWindow yalniz
   valuemask'taki alanlari okur (burada: maske yalniz CWColormap | CWEventMask iken swa'nin o iki alani okunur); atoms dizisi
   n eleman okunabilir.
   Her model on kosulu IDDIA eder (ATS'in verdigi argumanin dogrulugu ispatlanan seydir), sonucu belirlenimsiz birakir.
   Karsilastirma degerleri (olay maskesi, ipucu alanlari) ATS kaynagindan bagimsiz, burada ayrica yazilmistir. */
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
static int g_minw; /* create_window_with_hints'e verilen en kucuk genislik */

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
  MP_CHECK(g_map == 0, "ipucu eslemeden (XMapWindow) once yazilir: pencere yoneticisi ilk eslemede okur");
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

#include "win_x11_x11_window_dats.c"

void p_window_adapters(void) {
  void *d = malloc(1);
  __CPROVER_assume(d != NULL);
  XVisualInfo *vi = malloc(sizeof *vi); /* cizim arka ucunun verdigi: XVisualInfo (visual, depth Xlib'in) */
  __CPROVER_assume(vi != NULL);
  g_vi_visual = (void *)vi->visual;
  g_vi_depth = vi->depth;
  g_root = nondet_ulong();
  int w = nondet_int(), h = nondet_int();
  MP_ASSUME_TYPE(w > 0 && h > 0); /* create_window_with_hints{w,h:pos} */
  g_minw = nondet_int();
  g_win = L_win_x11_x11_window__create_window_with_hints(d, g_root, vi, w, h, g_minw, "MinePaint");
  MP_CHECK(g_win == g_created, "pencere = XCreateWindow sonucu");
  MP_CHECK(g_hints == 1 && g_map == 1 && g_store == 1, "kurulum: boyut ipucu, esleme ve ad birer kez");
  unsigned long wm = L_win_x11_x11_window__setup_wm_protocols(d, g_win);
  MP_CHECK(wm == g_atom && g_protocols == 1, "setup_wm_protocols: atom doner, XSetWMProtocols bir kez");
  unsigned long cur = L_win_x11_x11_window__init_cursor(d, g_win);
  MP_CHECK(cur == g_cursor && g_cursor_made == 1, "init_cursor: imleci doner");
  MP_CHECK(g_logs == (g_proto_ret == 0 ? 1 : 0), "log: yalniz XSetWMProtocols 0 dondururse tek satir (baska ret yok)");
  MP_END();
}
