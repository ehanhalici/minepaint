/* tests/x11/gl_resize_shim.c: OpenGL + X11 ikilisinin sinama araya girisi (LD_PRELOAD; gl_resize.py). Pencere boyunu programin kendi
 * baglantisindan degistirir. Hatanin yeri ilk karedir: baglam etkinlesince tampon acilis boyunda ayrilir (burada bir piksel okunarak
 * zorlanir) ve surucu onu ilk sunmaya dek yenilemez; o arada buyuyen pencerenin yeni boyunu program ilk karede ogrenir. Sonra boyut
 * yuzlerce kare boyunca, sunmalarin arasinda da degisir. Her dock kopyasinda tamponun gercek boyu gorunum boyuyla karsilastirilir (glReadPixels tamponun disina yazmaz: bekci
 * degeri kalir). Bitince tek satir yazar: kopya sayisi, bozuk kopya sayisi ve kalici bozuk kopya sayisi. Pencere yoneticisi boyutu
 * kare ortasinda degistirirse kopya bir kareligine bozuk olabilir (program degisikligi henuz bilemez); kalici olan, pencerenin boyu
 * SETTLE kare boyunca ayni kaldigi halde yenilenmeyen bozuk kopyadir. */
#define _GNU_SOURCE
#include <GL/gl.h>
#include <GL/glx.h>
#include <X11/Xlib.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

enum { FBO_BINDING = 0x8CA6, FIRST = 6, LAST = 400, SETTLE = 4 };
static int copies, bad, kept, swaps, dirty, still;
static unsigned last_w, last_h;

static void *next(const char *name) { return dlsym(RTLD_NEXT, name); }

static int inside(int x, int y) {
  unsigned char p[4];
  memset(p, 0xAB, sizeof p);
  glReadPixels(x, y, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, p);
  return !(p[0] == 0xAB && p[1] == 0xAB && p[2] == 0xAB && p[3] == 0xAB);
}

static void watch(int x, int y, int w, int h) {
  GLint fbo = 0;
  glGetIntegerv(FBO_BINDING, &fbo);
  if (fbo != 0) return; /* tile cizimi: pencere tamponu degil */
  copies++;
  dirty = 0;
  if (!inside(x, y) || !inside(x + w - 1, y + h - 1)) {
    bad++;
    dirty = 1;
    fprintf(stderr, "gl_resize: kare %d: kopya (%d, %d) %dx%d tamponun disina tasiyor\n", swaps, x, y, w, h);
  }
}

void glCopyTexSubImage2D(GLenum t, GLint l, GLint xo, GLint yo, GLint x, GLint y, GLsizei w, GLsizei h) {
  void (*real)(GLenum, GLint, GLint, GLint, GLint, GLint, GLsizei, GLsizei);
  *(void **)&real = next("glCopyTexSubImage2D");
  real(t, l, xo, yo, x, y, w, h);
  watch(x, y, w, h);
}

void glCopyTexImage2D(GLenum t, GLint l, GLenum f, GLint x, GLint y, GLsizei w, GLsizei h, GLint b) {
  void (*real)(GLenum, GLint, GLenum, GLint, GLint, GLsizei, GLsizei, GLint);
  *(void **)&real = next("glCopyTexImage2D");
  real(t, l, f, x, y, w, h, b);
  watch(x, y, w, h);
}

Bool glXMakeCurrent(Display *d, GLXDrawable w, GLXContext c) {
  Bool (*real)(Display *, GLXDrawable, GLXContext);
  *(void **)&real = next("glXMakeCurrent");
  Bool ok = real(d, w, c);
  if (ok && c != NULL && swaps == 0) {
    (void)inside(0, 0);
    XResizeWindow(d, w, 1000, 900);
    XSync(d, False);
  }
  return ok;
}

/* Boylar: buyume, kuculme, ayni karede gidip donme, art arda karelerde degisme. */
void glXSwapBuffers(Display *d, GLXDrawable w) {
  void (*real)(Display *, GLXDrawable);
  *(void **)&real = next("glXSwapBuffers");
  real(d, w);
  Window root;
  int gx, gy;
  unsigned gw = 0, gh = 0, border, depth;
  XGetGeometry(d, w, &root, &gx, &gy, &gw, &gh, &border, &depth);
  still = gw == last_w && gh == last_h ? still + 1 : 0;
  last_w = gw, last_h = gh;
  if (dirty && still == SETTLE) kept++;
  int k = swaps++ - FIRST;
  if (k < 0 || k >= LAST) {
    if (k == LAST + 2 * SETTLE) fprintf(stderr, "gl_resize: kopya=%d bozuk=%d kalici=%d\n", copies, bad, kept);
    return;
  }
  static const int gap[4] = {1, 2, 3, 5};
  if (k % gap[(k / 40) % 4]) return;
  int n = k / gap[(k / 40) % 4];
  if (n % 7 == 6) XResizeWindow(d, w, 640, 480); /* gidip donme: iki olay ayni karede okunur */
  XResizeWindow(d, w, (unsigned)(800 + n * 37 % 400), (unsigned)(500 + n * 53 % 420));
  if (k + 1 == LAST || k >= LAST - 5) XResizeWindow(d, w, 1000, 900);
  XSync(d, False);
}
