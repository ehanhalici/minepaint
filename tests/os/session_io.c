/* tests/os/session_io.c: gercek oturum kaydi ve yuklemesi (window/effects.dats, ui/session.dats) GERCEK isletim sistemi arka
 * ucuyla. Ayni kaynak Linux'ta os_posix, Windows'ta os_win ile baglanir; yazdiklari dosyalar karsilastirilir (run_win.sh).
 * Argumanlar sirayla: `save` kaydet, `load` yeni durum kur ve yukle (stdout: politika), sayi: renk. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void *ostest_new(void);
void ostest_free(void *b);
void ostest_color(void *b, float c);
void ostest_save(void *b);
int ostest_load(void *b, int cr, void *ca);

void cv_on_wheel(int c, int mx, int my, int dy, void *ca) { (void)c, (void)mx, (void)my, (void)dy, (void)ca; }
void cv_set_brush_color(int c, float r, float g, float b, void *ca) { (void)c, (void)r, (void)g, (void)b, (void)ca; }
static float setting[65]; /* firca ayarlari: yazilan geri okunur */
void cv_set_brush_setting(int c, int id, float v, void *ca) { (void)c, (void)ca, setting[id] = v; }
void cv_apply_startup(int c, void *ca) { (void)c, (void)ca; }
void cv_apply_catalog_brush(int c, void *g, int i, void *ca) { (void)c, (void)g, (void)i, (void)ca; }
float cv_get_brush_setting(int c, int id, void *ca) { (void)c, (void)ca; return setting[id]; }

#define DL(n) void n(void);
#include "os_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "os_dl.h"
#undef DL

int main(int argc, char **argv) {
#define DL(n) n();
#include "os_dl.h"
#undef DL
  for (int i = 0; i < 65; i++) setting[i] = (float)i / 7.0f - 3.1f; /* yuvarlanan ondaliklar: iki snprintf ayni yazmali */
  void *box = ostest_new();
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "save") == 0) ostest_save(box);
    else if (strcmp(argv[i], "load") == 0) {
      memset(setting, 0, sizeof setting);
      ostest_free(box);
      box = ostest_new();
      printf("load %d\n", ostest_load(box, 0, NULL));
    } else ostest_color(box, (float)atof(argv[i]));
  }
  ostest_free(box);
  return 0;
}
