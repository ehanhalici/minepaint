/* tests/windows/gfx_gl_main.c: ortak sahnenin OpenGL surucusu (Linux; Xvfb ya da gercek ekran). gfx_gl <dizin> */
#include "gfx_scene.h"

#include <GL/gl.h>
#include <GL/glx.h>
#include <X11/Xlib.h>
#include <stdio.h>
#include <string.h>

void gfx_init(Gfx *g);

static Display *g_dpy;
static Window g_win;
static GLXContext g_ctx;

void sf_fit(Gfx *g, int w, int h) {
  (void)g;
  XResizeWindow(g_dpy, g_win, (unsigned)w, (unsigned)h);
  XSync(g_dpy, False);
  for (XWindowAttributes a; XGetWindowAttributes(g_dpy, g_win, &a) && (a.width != w || a.height != h);) XSync(g_dpy, False);
  glXSwapBuffers(g_dpy, g_win); /* surucu yeni boyu takasta ogrenir */
  glXMakeCurrent(g_dpy, g_win, g_ctx);
  glViewport(0, 0, w, h);
}

void sf_read(Gfx *g, int w, int h, unsigned char *out) {
  (void)g;
  glFinish();
  glPixelStorei(GL_PACK_ALIGNMENT, 1);
  for (int y = 0; y < h; y++) glReadPixels(0, h - 1 - y, w, 1, GL_RGB, GL_UNSIGNED_BYTE, out + (size_t)y * (size_t)w * 3);
}

void sf_present(Gfx *g) { (void)g; glXSwapBuffers(g_dpy, g_win); }

int main(int argc, char **argv) {
  int att[] = {GLX_RGBA, GLX_DOUBLEBUFFER, GLX_RED_SIZE, 8, GLX_GREEN_SIZE, 8, GLX_BLUE_SIZE, 8, None};
  g_dpy = argc > 1 ? XOpenDisplay(NULL) : NULL;
  XVisualInfo *vi = g_dpy ? glXChooseVisual(g_dpy, DefaultScreen(g_dpy), att) : NULL;
  if (!vi) { fprintf(stderr, "GL gorseli yok\n"); return 2; }
  XSetWindowAttributes wa;
  memset(&wa, 0, sizeof wa);
  wa.colormap = XCreateColormap(g_dpy, RootWindow(g_dpy, vi->screen), vi->visual, AllocNone);
  wa.override_redirect = True;
  g_win = XCreateWindow(g_dpy, RootWindow(g_dpy, vi->screen), 0, 0, 600, 400, 0, vi->depth, InputOutput, vi->visual, CWColormap | CWOverrideRedirect, &wa);
  XMapWindow(g_dpy, g_win);
  g_ctx = glXCreateContext(g_dpy, vi, NULL, True);
  glXMakeCurrent(g_dpy, g_win, g_ctx);
  fprintf(stderr, "gl: %s\n", (const char *)glGetString(GL_RENDERER));
  Gfx *g = gfx_new();
  gfx_init(g);
  int n = scene_run(g, argv[1]);
  int bad = (int)glGetError();
  gfx_free(g);
  glXMakeCurrent(g_dpy, None, NULL);
  glXDestroyContext(g_dpy, g_ctx);
  XCloseDisplay(g_dpy);
  fprintf(stderr, "gfx_gl: frames=%d gl_error=%d\n", n, bad);
  return n <= 0 || bad;
}
