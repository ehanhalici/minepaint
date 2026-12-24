/* tests/windows/gfx_egl_main.c: ortak sahnenin OpenGL surucusu GERCEK ekran kartinda, ekransiz (EGL aygit platformu, pbuffer).
 * gfx_egl <dizin> <renderD128 | renderD129 ...>. Pencere yerine sabit boylu pbuffer: iki koken de sol alttir. */
#include "gfx_scene.h"

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GL/gl.h>
#include <stdio.h>
#include <string.h>

enum { SIDE_W = 2048, SIDE_H = 2048, DEVICES = 16 };

void gfx_init(Gfx *g);

void sf_fit(Gfx *g, int w, int h) {
  (void)g;
  glViewport(0, 0, w, h);
}

void sf_read(Gfx *g, int w, int h, unsigned char *out) {
  (void)g;
  glFinish();
  glPixelStorei(GL_PACK_ALIGNMENT, 1);
  for (int y = 0; y < h; y++) glReadPixels(0, h - 1 - y, w, 1, GL_RGB, GL_UNSIGNED_BYTE, out + (size_t)y * (size_t)w * 3);
}

void sf_present(Gfx *g) { (void)g; }

static EGLDisplay open_node(const char *node) {
  PFNEGLQUERYDEVICESEXTPROC query = (PFNEGLQUERYDEVICESEXTPROC)eglGetProcAddress("eglQueryDevicesEXT");
  PFNEGLQUERYDEVICESTRINGEXTPROC text = (PFNEGLQUERYDEVICESTRINGEXTPROC)eglGetProcAddress("eglQueryDeviceStringEXT");
  PFNEGLGETPLATFORMDISPLAYEXTPROC open = (PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress("eglGetPlatformDisplayEXT");
  EGLDeviceEXT dev[DEVICES];
  EGLint n = 0;
  if (!query || !text || !open || !query(DEVICES, dev, &n)) return EGL_NO_DISPLAY;
  for (EGLint i = 0; i < n; i++) {
    const char *f = text(dev[i], EGL_DRM_RENDER_NODE_FILE_EXT);
    if (f && strstr(f, node)) return open(EGL_PLATFORM_DEVICE_EXT, dev[i], NULL);
  }
  return EGL_NO_DISPLAY;
}

int main(int argc, char **argv) {
  static const EGLint want[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8,
                                EGL_BLUE_SIZE, 8, EGL_NONE};
  static const EGLint size[] = {EGL_WIDTH, SIDE_W, EGL_HEIGHT, SIDE_H, EGL_NONE};
  if (argc < 3) return 2;
  EGLDisplay dpy = open_node(argv[2]);
  EGLConfig cfg;
  EGLint n = 0;
  if (dpy == EGL_NO_DISPLAY || !eglInitialize(dpy, NULL, NULL) || !eglBindAPI(EGL_OPENGL_API) || !eglChooseConfig(dpy, want, &cfg, 1, &n) || n < 1) {
    fprintf(stderr, "EGL aygiti acilamadi: %s\n", argv[2]);
    return 2;
  }
  EGLSurface s = eglCreatePbufferSurface(dpy, cfg, size);
  EGLContext c = eglCreateContext(dpy, cfg, EGL_NO_CONTEXT, NULL);
  if (!eglMakeCurrent(dpy, s, s, c)) return 2;
  fprintf(stderr, "gl: %s\n", (const char *)glGetString(GL_RENDERER));
  Gfx *g = gfx_new();
  gfx_init(g);
  n = scene_run(g, argv[1]);
  int bad = (int)glGetError();
  gfx_free(g);
  eglTerminate(dpy);
  fprintf(stderr, "gfx_egl: frames=%d gl_error=%d\n", (int)n, bad);
  return n <= 0 || bad;
}
