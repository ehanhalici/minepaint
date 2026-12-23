/* tests/fault/x_shim.c
 * LD_PRELOAD hata enjeksiyonu (X/GLX/saat): GERCEK minepaint ikilisinin Xlib, XInput2, GLX, clock_gettime ve nanosleep
 * cagrilarinin secilen N. cagrisina beklenmeyen donus verir ve XNextEvent'in dondurdugu secilen olaylarin alanlarini
 * degistirir (dis veri: aralik disi zaman/atom/buton/konum). Kaynak degisikligi gerektirmez; scripts/fault_tests.sh
 * clang ile derler (fault_shim.c ile ayni kalip). malloc ve bellek islevleri araya ALINMAZ (ASan ile cakisir).
 *
 * Yalniz uygulama ikilisinin KENDI cagrilari sayilir: donus adresi ana yurutulebilirin yuklenen kesimlerinde degilse
 * (Mesa, libX11 ic cagrilari, libc) cagri dogrudan gercek isleve gider ve sayilmaz.
 *
 * Ortam:
 *   MP_XFAULT="op[:n],..."  op'un uygulama cagrilarinin n. si (varsayilan 1; 0 = hepsi) basarisiz olur:
 *     clock_gettime   -1/EINVAL (ts yazilmaz)          nanosleep       -1/EINTR (uyumaz)
 *     XNextEvent      gercek cagri, donus 1 (beklenen 0) XPeekEvent      donus 0 (beklenen 1; asagiya bakiniz)
 *     XPending        gercek cagri, donus -1           XCloseDisplay   gercek cagri, donus 1 (beklenen 0)
 *     XMapWindow XStoreName XDefineCursor XDestroyWindow XFreeCursor XFree
 *                     gercek cagri, donus 0 (beklenen 1)
 *                     (CPU arka ucu: XFreeGC ayni; XPutImage gercek cagri, donus 1, beklenen 0)
 *     XSetWMProtocols gercek cagri, donus 0 (Status basarisiz)
 *     XGetVisualInfo  NULL, sayi 0 (cagri yok)         XCreateGC       NULL (cagri yok)
 *     XQueryExtension False (cagri yok)                XIQueryVersion  BadRequest (cagri yok)
 *     XISelectEvents  BadValue (cagri yok)             glXChooseVisual NULL (cagri yok)
 *     glXCreateContext NULL (cagri yok)
 *     glXMakeCurrent  drawable != None cagrisi: False (cagri yok)
 *     glXMakeCurrentNone drawable == None cagrisi (baglami birakma): gercek cagri, donus False
 *     XResourceManagerString  gercek cagri yok; donus MP_XRM dizgesi (`\n` iki karakteri satir sonuna, `\t` sekmeye
 *                     cevrilir; en cok 4095 bayt) ya da MP_XRM bos/tanimsizsa NULL (kaynak veritabani yok)
 *   XPeekEvent enjeksiyonu bekliyorken uygulamanin XEventsQueued cagrisi en az 1 doner (bakis yolu kuyruk bos olsa da
 *   kosar); enjekte edilen XPeekEvent kuyrukta olay varsa gercek XPeekEvent'i cagirir, yoksa olayi sifirlar.
 *   MP_XEV="alan@n=deger,..."  XNextEvent'in uygulamaya dondurdugu n. ilgili olayin alanini degistirir:
 *     motion_x motion_y motion_time   n. MotionNotify'in x / y / time alani
 *     button_time button_button       n. ButtonPress'in time / button alani
 *     configure_w                     n. ConfigureNotify'in width alani
 *     motion_client                   n. MotionNotify ClientMessage'a cevrilir (format 32, data.l[0] = deger)
 *   MP_XFAULT_LOG=<dosya>   her sayilan cagri `call <op> <k>`, her enjeksiyon `inject <op> <k>`, her degisiklik
 *                           `mutate <alan> <k> <deger>` satiri (ham write(2) ile).
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <link.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
#include <X11/Xlib.h>
#include <X11/extensions/XInput2.h>
#include <GL/glx.h>

enum {
  OP_CLOCK_GETTIME, OP_NANOSLEEP, OP_XNEXTEVENT, OP_XPEEKEVENT, OP_XPENDING, OP_XCLOSEDISPLAY, OP_XMAPWINDOW,
  OP_XSTORENAME, OP_XDEFINECURSOR, OP_XDESTROYWINDOW, OP_XFREECURSOR, OP_XFREE, OP_XSETWMPROTOCOLS,
  OP_XQUERYEXTENSION, OP_XIQUERYVERSION, OP_XISELECTEVENTS, OP_GLXCHOOSEVISUAL, OP_GLXCREATECONTEXT,
  OP_GLXMAKECURRENT, OP_GLXMAKECURRENTNONE, OP_XRESOURCEMANAGERSTRING, OP_XGETVISUALINFO, OP_XCREATEGC, OP_XFREEGC,
  OP_XPUTIMAGE, OP_N
};
static const char *const op_names[OP_N] = {
  "clock_gettime", "nanosleep", "XNextEvent", "XPeekEvent", "XPending", "XCloseDisplay", "XMapWindow",
  "XStoreName", "XDefineCursor", "XDestroyWindow", "XFreeCursor", "XFree", "XSetWMProtocols",
  "XQueryExtension", "XIQueryVersion", "XISelectEvents", "glXChooseVisual", "glXCreateContext",
  "glXMakeCurrent", "glXMakeCurrentNone", "XResourceManagerString", "XGetVisualInfo", "XCreateGC", "XFreeGC",
  "XPutImage"
};

enum { EV_MOTION_X, EV_MOTION_Y, EV_MOTION_TIME, EV_BUTTON_TIME, EV_BUTTON_BUTTON, EV_CONFIGURE_W, EV_MOTION_CLIENT, EV_N };
static const char *const ev_names[EV_N] = {
  "motion_x", "motion_y", "motion_time", "button_time", "button_button", "configure_w", "motion_client"
};

#define MAXMUT 64
static struct { int field, n; long long value; } g_mut[MAXMUT];
static int g_nmut;

static int g_ready;
static int g_fail_at[OP_N]; /* -1: enjeksiyon yok; 0: hepsi; k: k. cagri */
static int g_calls[OP_N];
static int g_injected[OP_N];
static int g_nmotion, g_nbutton, g_nconfigure;
static char g_log[1024];
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;

/* Ana yurutulebilirin yuklenen kesimleri (dl_iterate_phdr'nin ilk nesnesi). */
#define MAXSEG 16
static struct { uintptr_t lo, hi; } g_seg[MAXSEG];
static int g_nseg;

static int phdr_cb(struct dl_phdr_info *info, size_t size, void *data) {
  int i;
  (void)size; (void)data;
  for (i = 0; i < info->dlpi_phnum && g_nseg < MAXSEG; i++) {
    const ElfW(Phdr) *p = &info->dlpi_phdr[i];
    if (p->p_type == PT_LOAD) {
      g_seg[g_nseg].lo = info->dlpi_addr + p->p_vaddr;
      g_seg[g_nseg].hi = info->dlpi_addr + p->p_vaddr + p->p_memsz;
      g_nseg++;
    }
  }
  return 1; /* yalniz ilk nesne: ana program */
}

static void init(void) {
  const char *s;
  int i;
  if (g_ready) return;
  for (i = 0; i < OP_N; i++) g_fail_at[i] = -1;
  if ((s = getenv("MP_XFAULT_LOG")) && *s) snprintf(g_log, sizeof g_log, "%s", s);
  if ((s = getenv("MP_XFAULT")) && *s) {
    char buf[512], *tok, *save = NULL;
    snprintf(buf, sizeof buf, "%s", s);
    for (tok = strtok_r(buf, ",", &save); tok; tok = strtok_r(NULL, ",", &save)) {
      char *colon = strchr(tok, ':');
      int n = 1;
      if (colon) { *colon = 0; n = atoi(colon + 1); }
      for (i = 0; i < OP_N; i++)
        if (strcmp(tok, op_names[i]) == 0) g_fail_at[i] = n;
    }
  }
  if ((s = getenv("MP_XEV")) && *s) {
    char buf[512], *tok, *save = NULL;
    snprintf(buf, sizeof buf, "%s", s);
    for (tok = strtok_r(buf, ",", &save); tok && g_nmut < MAXMUT; tok = strtok_r(NULL, ",", &save)) {
      char name[32];
      int n;
      long long v;
      if (sscanf(tok, "%31[^@]@%d=%lli", name, &n, &v) != 3) continue;
      for (i = 0; i < EV_N; i++) {
        if (strcmp(name, ev_names[i]) == 0) {
          g_mut[g_nmut].field = i;
          g_mut[g_nmut].n = n;
          g_mut[g_nmut].value = v;
          g_nmut++;
        }
      }
    }
  }
  dl_iterate_phdr(phdr_cb, NULL);
  g_ready = 1;
}

static int from_app(const void *ret) {
  uintptr_t a = (uintptr_t)ret;
  int i;
  for (i = 0; i < g_nseg; i++)
    if (a >= g_seg[i].lo && a < g_seg[i].hi) return 1;
  return 0;
}

static void logline(const char *fmt, const char *name, int k, long long v, int with_v) {
  char line[256];
  int fd, n;
  if (!g_log[0]) return;
  if (with_v) n = snprintf(line, sizeof line, fmt, name, k, v);
  else n = snprintf(line, sizeof line, fmt, name, k);
  fd = open(g_log, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0644);
  if (fd < 0) return;
  if (write(fd, line, (size_t)n) < 0) { /* gunluk en iyi caba */ }
  close(fd);
}

/* Uygulama cagrisini sayar; bu cagri basarisiz olacaksa 1. */
static int hit(int op, const void *ret) {
  int k, fail;
  init();
  if (!from_app(ret)) return 0;
  pthread_mutex_lock(&g_mu);
  k = ++g_calls[op];
  fail = g_fail_at[op] == 0 || g_fail_at[op] == k;
  if (fail) g_injected[op]++;
  pthread_mutex_unlock(&g_mu);
  logline("call %s %d\n", op_names[op], k, 0, 0);
  if (fail) logline("inject %s %d\n", op_names[op], k, 0, 0);
  return fail;
}

#define REAL(ret, name, args) \
  static ret(*real_##name) args; \
  if (!real_##name) real_##name = (ret(*) args)dlsym(RTLD_NEXT, #name)

#define RA __builtin_return_address(0)

/* ------------------------------------------------------------------ saat */
int clock_gettime(clockid_t clk, struct timespec *ts) {
  REAL(int, clock_gettime, (clockid_t, struct timespec *));
  if (hit(OP_CLOCK_GETTIME, RA)) { errno = EINVAL; return -1; }
  return real_clock_gettime(clk, ts);
}

int nanosleep(const struct timespec *req, struct timespec *rem) {
  REAL(int, nanosleep, (const struct timespec *, struct timespec *));
  if (hit(OP_NANOSLEEP, RA)) { errno = EINTR; return -1; }
  return real_nanosleep(req, rem);
}

/* ------------------------------------------------------------------ olaylar */
static void mutate(int field, int k, XEvent *ev) {
  int i;
  for (i = 0; i < g_nmut; i++) {
    long long v = g_mut[i].value;
    if (g_mut[i].field != field || g_mut[i].n != k) continue;
    switch (field) {
    case EV_MOTION_X: ev->xmotion.x = (int)v; break;
    case EV_MOTION_Y: ev->xmotion.y = (int)v; break;
    case EV_MOTION_TIME: ev->xmotion.time = (Time)v; break;
    case EV_BUTTON_TIME: ev->xbutton.time = (Time)v; break;
    case EV_BUTTON_BUTTON: ev->xbutton.button = (unsigned int)v; break;
    case EV_CONFIGURE_W: ev->xconfigure.width = (int)v; break;
    case EV_MOTION_CLIENT: {
      Window w = ev->xmotion.window;
      Display *d = ev->xmotion.display;
      memset(ev, 0, sizeof *ev);
      ev->xclient.type = ClientMessage;
      ev->xclient.display = d;
      ev->xclient.window = w;
      ev->xclient.format = 32;
      ev->xclient.data.l[0] = (long)v;
      break;
    }
    default: break;
    }
    logline("mutate %s %d %lld\n", ev_names[field], k, v, 1);
  }
}

static void mutate_event(XEvent *ev) {
  int k;
  if (g_nmut == 0) return;
  switch (ev->type) {
  case MotionNotify:
    k = ++g_nmotion;
    mutate(EV_MOTION_X, k, ev);
    mutate(EV_MOTION_Y, k, ev);
    mutate(EV_MOTION_TIME, k, ev);
    mutate(EV_MOTION_CLIENT, k, ev);
    break;
  case ButtonPress:
    k = ++g_nbutton;
    mutate(EV_BUTTON_TIME, k, ev);
    mutate(EV_BUTTON_BUTTON, k, ev);
    break;
  case ConfigureNotify:
    k = ++g_nconfigure;
    mutate(EV_CONFIGURE_W, k, ev);
    break;
  default:
    break;
  }
}

int XNextEvent(Display *d, XEvent *ev) {
  REAL(int, XNextEvent, (Display *, XEvent *));
  int app, fail, r;
  init();
  app = from_app(RA);
  fail = hit(OP_XNEXTEVENT, RA);
  r = real_XNextEvent(d, ev);
  if (app) mutate_event(ev);
  return fail ? 1 : r;
}

static int peek_pending(void) {
  return g_fail_at[OP_XPEEKEVENT] > 0 && g_injected[OP_XPEEKEVENT] == 0;
}

int XEventsQueued(Display *d, int mode) {
  REAL(int, XEventsQueued, (Display *, int));
  int r = real_XEventsQueued(d, mode);
  init();
  if (from_app(RA) && peek_pending() && r < 1) return 1;
  return r;
}

int XPeekEvent(Display *d, XEvent *ev) {
  REAL(int, XPeekEvent, (Display *, XEvent *));
  REAL(int, XEventsQueued, (Display *, int));
  if (hit(OP_XPEEKEVENT, RA)) {
    if (real_XEventsQueued(d, QueuedAlready) > 0) real_XPeekEvent(d, ev);
    else memset(ev, 0, sizeof *ev);
    return 0;
  }
  return real_XPeekEvent(d, ev);
}

int XPending(Display *d) {
  REAL(int, XPending, (Display *));
  int fail = hit(OP_XPENDING, RA);
  int r = real_XPending(d);
  return fail ? -1 : r;
}

/* ------------------------------------------------------------------ bilgi tasimayan donusler */
int XCloseDisplay(Display *d) {
  REAL(int, XCloseDisplay, (Display *));
  int fail = hit(OP_XCLOSEDISPLAY, RA);
  int r = real_XCloseDisplay(d);
  return fail ? 1 : r;
}

#define RET_ZERO_ON_FAIL(op, call) do { int fail_ = hit(op, RA); int r_ = (call); return fail_ ? 0 : r_; } while (0)

int XMapWindow(Display *d, Window w) {
  REAL(int, XMapWindow, (Display *, Window));
  RET_ZERO_ON_FAIL(OP_XMAPWINDOW, real_XMapWindow(d, w));
}

int XStoreName(Display *d, Window w, _Xconst char *name) {
  REAL(int, XStoreName, (Display *, Window, _Xconst char *));
  RET_ZERO_ON_FAIL(OP_XSTORENAME, real_XStoreName(d, w, name));
}

int XDefineCursor(Display *d, Window w, Cursor c) {
  REAL(int, XDefineCursor, (Display *, Window, Cursor));
  RET_ZERO_ON_FAIL(OP_XDEFINECURSOR, real_XDefineCursor(d, w, c));
}

int XDestroyWindow(Display *d, Window w) {
  REAL(int, XDestroyWindow, (Display *, Window));
  RET_ZERO_ON_FAIL(OP_XDESTROYWINDOW, real_XDestroyWindow(d, w));
}

int XFreeCursor(Display *d, Cursor c) {
  REAL(int, XFreeCursor, (Display *, Cursor));
  RET_ZERO_ON_FAIL(OP_XFREECURSOR, real_XFreeCursor(d, c));
}

int XFree(void *p) {
  REAL(int, XFree, (void *));
  RET_ZERO_ON_FAIL(OP_XFREE, real_XFree(p));
}

Status XSetWMProtocols(Display *d, Window w, Atom *protocols, int n) {
  REAL(Status, XSetWMProtocols, (Display *, Window, Atom *, int));
  RET_ZERO_ON_FAIL(OP_XSETWMPROTOCOLS, real_XSetWMProtocols(d, w, protocols, n));
}

/* ------------------------------------------------------------------ kaynak veritabani (HiDPI Xft.dpi) */
static char g_xrm[4096];

char *XResourceManagerString(Display *d) {
  REAL(char *, XResourceManagerString, (Display *));
  if (hit(OP_XRESOURCEMANAGERSTRING, RA)) {
    const char *s = getenv("MP_XRM");
    size_t i = 0;
    if (!s || !*s) return NULL;
    for (; *s && i + 1 < sizeof g_xrm; s++) {
      if (s[0] == '\\' && s[1] == 'n') { g_xrm[i++] = '\n'; s++; }
      else if (s[0] == '\\' && s[1] == 't') { g_xrm[i++] = '\t'; s++; }
      else g_xrm[i++] = *s;
    }
    g_xrm[i] = 0;
    return g_xrm;
  }
  return real_XResourceManagerString(d);
}

/* ------------------------------------------------------------------ XInput2 kurulumu */
Bool XQueryExtension(Display *d, _Xconst char *name, int *op, int *ev, int *err) {
  REAL(Bool, XQueryExtension, (Display *, _Xconst char *, int *, int *, int *));
  if (hit(OP_XQUERYEXTENSION, RA)) { *op = 0; *ev = 0; *err = 0; return False; }
  return real_XQueryExtension(d, name, op, ev, err);
}

Status XIQueryVersion(Display *d, int *maj, int *min) {
  REAL(Status, XIQueryVersion, (Display *, int *, int *));
  if (hit(OP_XIQUERYVERSION, RA)) return BadRequest;
  return real_XIQueryVersion(d, maj, min);
}

Status XISelectEvents(Display *d, Window w, XIEventMask *masks, int n) {
  REAL(Status, XISelectEvents, (Display *, Window, XIEventMask *, int));
  if (hit(OP_XISELECTEVENTS, RA)) return BadValue;
  return real_XISelectEvents(d, w, masks, n);
}

/* ------------------------------------------------------------------ CPU arka ucu (win_x11/image.dats) */
XVisualInfo *XGetVisualInfo(Display *d, long mask, XVisualInfo *want, int *n) {
  REAL(XVisualInfo *, XGetVisualInfo, (Display *, long, XVisualInfo *, int *));
  if (hit(OP_XGETVISUALINFO, RA)) { *n = 0; return NULL; }
  return real_XGetVisualInfo(d, mask, want, n);
}

GC XCreateGC(Display *d, Drawable w, unsigned long mask, XGCValues *v) {
  REAL(GC, XCreateGC, (Display *, Drawable, unsigned long, XGCValues *));
  if (hit(OP_XCREATEGC, RA)) return NULL;
  return real_XCreateGC(d, w, mask, v);
}

int XFreeGC(Display *d, GC gc) {
  REAL(int, XFreeGC, (Display *, GC));
  RET_ZERO_ON_FAIL(OP_XFREEGC, real_XFreeGC(d, gc));
}

int XPutImage(Display *d, Drawable w, GC gc, XImage *im, int sx, int sy, int x, int y, unsigned wd, unsigned ht) {
  REAL(int, XPutImage, (Display *, Drawable, GC, XImage *, int, int, int, int, unsigned, unsigned));
  int fail = hit(OP_XPUTIMAGE, RA);
  int r = real_XPutImage(d, w, gc, im, sx, sy, x, y, wd, ht);
  return fail ? 1 : r;
}

/* ------------------------------------------------------------------ GLX */
XVisualInfo *glXChooseVisual(Display *d, int screen, int *attr) {
  REAL(XVisualInfo *, glXChooseVisual, (Display *, int, int *));
  if (hit(OP_GLXCHOOSEVISUAL, RA)) return NULL;
  return real_glXChooseVisual(d, screen, attr);
}

GLXContext glXCreateContext(Display *d, XVisualInfo *vis, GLXContext share, Bool direct) {
  REAL(GLXContext, glXCreateContext, (Display *, XVisualInfo *, GLXContext, Bool));
  if (hit(OP_GLXCREATECONTEXT, RA)) return NULL;
  return real_glXCreateContext(d, vis, share, direct);
}

Bool glXMakeCurrent(Display *d, GLXDrawable dr, GLXContext c) {
  REAL(Bool, glXMakeCurrent, (Display *, GLXDrawable, GLXContext));
  if (dr != None) {
    if (hit(OP_GLXMAKECURRENT, RA)) return False;
    return real_glXMakeCurrent(d, dr, c);
  } else {
    int fail = hit(OP_GLXMAKECURRENTNONE, RA);
    Bool r = real_glXMakeCurrent(d, dr, c);
    return fail ? False : r;
  }
}
