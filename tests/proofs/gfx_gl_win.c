/* tests/proofs/gfx_gl_win.c: OpenGL arka ucunun pencere yarisi (src/gfx_gl/gl_win.dats gfx_win_visual), patsopt'un URETTIGI
   C uzerinde (x11/visual_box.dats ayri birim). GUVENILEN TABAN: glXChooseVisual, C sembol duzeyinde BELGELENMIS
   sozlesmesiyle modellenir: attrib listesi 0 ile biter ve her anahtar belgelenmis bir GLX anahtaridir; model on kosulu
   IDDIA eder, sonucu belirlenimsiz birakir. */
#include "proof.h"

#define DPY_OK(d) MP_CHECK((d) != NULL, "GLX: Display NULL degil")

static int g_logs, g_calls, g_null;
void log_error(void *msg) { MP_CHECK(msg != NULL, "log_error: mesaj NULL degil"); g_logs++; }
static int g_choose_screen;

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
  g_calls++;
  g_null = nondet_bool();
  if (g_null) return NULL;
  XVisualInfo *v = malloc(sizeof *v);
  __CPROVER_assume(v != NULL);
  return v;
}

#include "gfx_gl_gl_win_dats.c"

void p_gfx_gl_visual(void) {
  void *d = malloc(1);
  __CPROVER_assume(d != NULL);
  g_choose_screen = nondet_int();
  void *r = gfx_win_visual(d, g_choose_screen);
  MP_CHECK(g_calls == 1, "gfx_win_visual: glXChooseVisual tam bir kez");
  MP_CHECK((r == NULL) == (g_null != 0), "gfx_win_visual: None_vt yalniz ve ancak gorsel NULL ise");
  MP_CHECK(g_logs == (g_null ? 1 : 0), "gfx_win_visual: tek log satiri yalniz gorsel yokken");
  MP_END();
}
