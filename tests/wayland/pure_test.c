/* tests/wayland/pure_test.c: win_wl saf cekirdeginin tam sayimlari (kayan nokta: CBMC'ye agir, uzay kucuk).
 * Basinc: tablet-v2'nin 65536 degerinin hepsi: [0, 1], artan, uclar tam 0 ve 1, bolumun (double) tek yuvarlamasi; basinc ekseni
 * olmayan aygit (-1) varsayilan fare basincini alir. */
#include <stdio.h>
#include <string.h>

extern float wl_pen_pressure(int p);
float input_get_default_pressure(void) { return 0.8125f; } /* window/input.dats yerine: deger aynen gecmeli */

int main(void) {
  long bad = 0;
  float prev = -1.0f;
  for (int p = 0; p <= 65535; p++) {
    float v = wl_pen_pressure(p), want = (float)((double)p / 65535.0);
    if (!(v >= 0.0f && v <= 1.0f) || !(v > prev) || memcmp(&v, &want, sizeof v) != 0) bad++;
    prev = v;
  }
  if (wl_pen_pressure(0) != 0.0f || wl_pen_pressure(65535) != 1.0f) bad++;
  if (wl_pen_pressure(-1) != input_get_default_pressure()) bad++;
  printf("pure_test: 65536 basinc degeri, fail=%ld\n", bad);
  return bad != 0;
}
