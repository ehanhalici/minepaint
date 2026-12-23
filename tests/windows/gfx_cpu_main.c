/* tests/windows/gfx_cpu_main.c: ortak sahnenin CPU surucusu (piksel referansi). gfx_cpu <dizin> */
#include "gfx_scene.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

/* tests/gfx_cpu/scene_glue.dats */
unsigned char *scn_frame(Gfx *g);
void scn_expose(Gfx *g);
void scn_send(Gfx *g, int ok);
void scnc_send(int x0, int x1, int y0, int y1);
void *gfx_resize(int w, int h, Gfx *g);

void scnc_send(int x0, int x1, int y0, int y1) { (void)x0; (void)x1; (void)y0; (void)y1; }

void sf_fit(Gfx *g, int w, int h) {
  if ((intptr_t)gfx_resize(w, h, g) != 0) { fprintf(stderr, "goruntu boyutu\n"); exit(2); }
}

void sf_read(Gfx *g, int w, int h, unsigned char *out) {
  const unsigned char *p = scn_frame(g);
  for (size_t i = 0; i < (size_t)w * (size_t)h; i++) { out[3 * i] = p[4 * i + 2]; out[3 * i + 1] = p[4 * i + 1]; out[3 * i + 2] = p[4 * i]; }
}

void sf_present(Gfx *g) { scn_send(g, 1); scn_expose(g); }

int main(int argc, char **argv) {
  if (argc < 2) return 2;
  Gfx *g = gfx_new();
  int n = scene_run(g, argv[1]);
  gfx_free(g);
  fprintf(stderr, "gfx_cpu: frames=%d\n", n);
  return n <= 0;
}
