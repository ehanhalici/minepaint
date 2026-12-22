/* tests/proofs/ascii_ci.c: sys/ascii_ci.dats (uretilen C). Eski libc aramasinin (GNU uzantisi; "C" yerel ayari) TANIMI
   burada bagimsiz yazilir ve uretilen ATS onunla karsilastirilir.

   Tanim: has(h, p) <=> bir i <= strlen(h) icin, her j < strlen(p): h[i + j] != 0 ve low(h[i + j]) = low(p[j]).

   p_ascii_fold      her bayt kodu: low'un tanimi, sonuc [0, 255] ve 'A'..'Z' disinda (SINIRSIZ: tum 256 deger).
   p_str_has_ci      her samanlik (en cok HMAX bayt, icerik keyfi, NUL herhangi bir yerde) ve her aranan (en cok PMAX bayt):
                     sonuc = has(h, p); okumalar nesne icinde (h ve p tam boyutlu nesneler, --pointer-check).
   p_text_has_ci     ayni ozellik, TCAP baytlik muhurlu metin tamponu icin (son bayt NUL).
   p_keywords        uygulamanin aradigi 13 sabit sozcuk, her HMAX baytlik samanlikta: sonuc = has(h, sozcuk).
   Sinirin (HMAX / PMAX) otesi, tumevarim (elle): str_match(i, j) yalniz h[i + j], p[j] ve str_match(i, j + 1)'e; str_find(i)
   yalniz str_match(i, 0), h[i] ve str_find(i + 1)'e bakar; iki govde de i ve j'den bagimsizdir, yani sinirli ispat her adim
   turunu (eslesme, uyusmazlik, h sonu, p sonu) kapsar. Dongulerin sonlanmasi ve indeks sinirlari genel n icin TIPTEDIR. */
#include "proof.h"
#include "sys_ascii_ci_dats.c"

#ifndef HMAX
#define HMAX 6
#endif
#ifndef PMAX
#define PMAX 3
#endif
#define TCAP (HMAX + 1)

/* bayt kodu: CBMC'nin --conversion-check'i acik kalsin diye donusumsuz */
static int u8(char c) { return c < 0 ? c + 256 : c; }
static int low(int c) { return c >= 'A' && c <= 'Z' ? c - 'A' + 'a' : c; }

/* Bagimsiz tanim: nicelikler sinirli dongu, erken cikis yok. */
static int spec_has(const char *h, const char *p, int hcap, int pcap) {
  int hl = 0, pl = 0, any = 0;
  while (hl < hcap && h[hl] != 0) hl++;
  while (pl < pcap && p[pl] != 0) pl++;
  for (int i = 0; i <= hl; i++) {
    int all = i + pl <= hl;
    for (int j = 0; j < pl; j++)
      if (i + j < hl) all = all && low(u8(h[i + j])) == low(u8(p[j]));
    any = any || all;
  }
  return any;
}

void p_ascii_fold(void) {
  int c = nondet_int();
  MP_ASSUME_TYPE(0 <= c && c <= 255);
  int r = ascii_fold(c);
  MP_CHECK(r == low(c), "ascii_fold: 'A'..'Z' -> 'a'..'z', digerleri aynen");
  MP_CHECK(0 <= r && r <= 255 && !(65 <= r && r <= 90), "ascii_fold: sonuc FoldedByte");
  MP_CHECK(ascii_fold(r) == r, "ascii_fold: idempotent");
  MP_END();
}

void p_str_has_ci(void) {
  char h[HMAX + 1], p[PMAX + 1]; /* belirlenimsiz icerik */
  h[HMAX] = 0, p[PMAX] = 0;
  int got = str_has_ci(h, p) ? 1 : 0;
  MP_CHECK(got == spec_has(h, p, HMAX, PMAX), "str_has_ci = tanim");
  MP_END();
}

void p_text_has_ci(void) {
  char *t = malloc(TCAP), p[PMAX + 1];
  __CPROVER_assume(t != NULL);
  t[TCAP - 1] = 0, p[PMAX] = 0; /* Text(n): son bayt NUL (buf.sats) */
  int got = text_has_ci(t, TCAP, p) ? 1 : 0;
  MP_CHECK(got == spec_has(t, p, HMAX, PMAX), "text_has_ci = tanim");
  free(t);
  MP_END();
}

void p_keywords(void) {
  static const char *const kw[13] = {"mouse", "eraser", "pen", "stylus", "wacom", "tablet", "huion",
                                     "xp-pen", "xppen", "ugee", "gaomon", "digitizer", "pressure"};
  int k = nondet_int();
  MP_ASSUME_TYPE(0 <= k && k < 13);
  char h[HMAX + 1];
  h[HMAX] = 0;
  const char *p = kw[k];
  int got = str_has_ci(h, (char *)p) ? 1 : 0;
  MP_CHECK(got == spec_has(h, p, HMAX, 9), "uygulamanin sozcukleri: str_has_ci = tanim");
  MP_END();
}
