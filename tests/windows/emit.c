/* tests/windows/emit.c: driver.dats'in olaylarini tek satirlik metne cevirir (win32_harness.c ve window_main.c ortak).
 * Bicim: configure G Y | close | key+ AD KARAKTER ZAMAN | key- ... | pen nib|eraser BASINC | press TUS X Y ZAMAN | release ... |
 * move X Y TUTULAN ZAMAN | range | focus_out | expose. ZAMAN: ileti zamani (milisaniye). key-'den sonraki `=`: kuyrukta ayni zamanli basma var
 * (window/step_pure.dats paired_press: otomatik tekrar). */
#include <stdbool.h>
#include <stdio.h>
#include "emit.h"

#define DL(p) int p##flag = 0; void p(void);
#include "dl.h"
#undef DL
#define DL(p) p();
void drv_dynload(void) {
#include "dl.h"
}

int drv_q, drv_verdict;
void drv_scale(int q, int verdict) { drv_q = q; drv_verdict = verdict; }

void drv_emit(int kind, int x, int y, int w, int h, int btn, int held, int key, unsigned long key_time, int ch, int close,
              double etime, float pressure, int eraser, int paired) {
  static const char *const B[] = {"none", "L", "M", "R", "up", "down"}, *const K[] = {"other", "escape", "space", "undo", "redo"};
  char s[128];
  long long ms = (long long)(etime * 1000.0 + 0.5);
  switch (kind) {
    case 0: snprintf(s, sizeof s, "configure %d %d", w, h); break;
    case 1: snprintf(s, sizeof s, close == 1 ? "close" : close == 2 ? "save" : "client"); break;
    case 2: snprintf(s, sizeof s, "key+ %s %d %lu", K[key], ch, key_time); break;
    case 3: snprintf(s, sizeof s, "key- %s %d %lu%s", K[key], ch, key_time, paired ? " =" : ""); break;
    case 4: snprintf(s, sizeof s, "pen %s %.3f", eraser ? "eraser" : "nib", (double)pressure); break;
    case 5: snprintf(s, sizeof s, "press %s %d %d %lld", B[btn], x, y, ms); break;
    case 6: snprintf(s, sizeof s, "release %s %d %d %lld", B[btn], x, y, ms); break;
    case 7: snprintf(s, sizeof s, "move %d %d %s %lld", x, y, B[held], ms); break;
    case 9: snprintf(s, sizeof s, "range"); break;
    case 10: snprintf(s, sizeof s, "focus_out"); break;
    case 11: snprintf(s, sizeof s, "expose"); break;
    default: snprintf(s, sizeof s, "other"); break;
  }
  drv_line(s);
}
