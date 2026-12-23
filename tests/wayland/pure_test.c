/* tests/wayland/pure_test.c: win_wl saf cekirdeginin tam sayimlari (kayan nokta: CBMC'ye agir, uzay kucuk).
 * Basinc: tablet-v2'nin 65536 degerinin hepsi: [0, 1], artan, uclar tam 0 ve 1, bolumun (double) tek yuvarlamasi; basinc ekseni
 * olmayan aygit (-1) varsayilan fare basincini alir.
 * Soket yolu: her dizin ve ad boyu (0..120), ad mutlak ya da goreli: snprintf ile yazilan yolla ayni ya da ret; dizinin kalani 0.
 * Imlec: 24..72 butun boylar, her piksel dogru yerde, havuzun kalani degismez. */
#include <stdint.h>
#include <stdio.h>
#include <string.h>

extern float wl_pen_pressure(int p);
float input_get_default_pressure(void) { return 0.8125f; } /* window/input.dats yerine: deger aynen gecmeli */

extern int wl_sun_path_set(char *p, const char *dir, const char *name);
extern void wl_cursor_draw(unsigned char *b, int c);
extern unsigned wl_cursor_word(int c, int x, int y);

static long sun_paths(long *n) {
  long bad = 0;
  static char dir[128], name[128], want[400];
  for (int abs = 0; abs < 2; abs++)
    for (int a = 0; a <= 120; a++)
      for (int b = 0; b <= 120; b++) {
        for (int i = 0; i < 121; i++) dir[i] = i < a ? (char)('a' + i % 23) : 0, name[i] = i < b ? (char)('A' + i % 19) : 0;
        if (abs && b > 0) name[0] = '/';
        const char *nm = b ? name : "wayland-0";
        int full = abs && b > 0, len = full ? snprintf(want, sizeof want, "%s", nm) : snprintf(want, sizeof want, "%s/%s", dir, nm);
        _Bool ok = len < 108 && (full || a > 0);
        char p[108];
        memset(p, 0x5a, sizeof p);
        int got = wl_sun_path_set(p, dir, name) != 0;
        if (got != ok) bad++;
        if (ok) {
          char w[108] = {0};
          memcpy(w, want, (size_t)len);
          if (memcmp(p, w, sizeof w) != 0) bad++;
        } else if (memchr(p, 0, sizeof p) == NULL) {
          bad++;
        }
        ++*n;
      }
  return bad;
}

static long cursors(long *n) {
  static unsigned char b[20736];
  long bad = 0;
  for (int c = 24; c <= 72; c++) {
    memset(b, 0xa5, sizeof b);
    wl_cursor_draw(b, c);
    for (int k = 0; k < 20736 / 4; k++, ++*n) {
      uint32_t got, want = k < c * c ? wl_cursor_word(c, k % c, k / c) : 0xa5a5a5a5u;
      memcpy(&got, b + 4 * k, 4);
      if (got != want) bad++;
    }
  }
  return bad;
}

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
  long np = 0, nc = 0;
  bad += sun_paths(&np) + cursors(&nc);
  printf("pure_test: 65536 basinc degeri, %ld soket yolu, %ld imlec pikseli, fail=%ld\n", np, nc, bad);
  return bad != 0;
}
