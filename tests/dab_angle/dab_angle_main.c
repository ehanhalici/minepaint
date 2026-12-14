/* tests/dab_angle/dab_angle_main.c: canvas/dab_pure.dats dab_angle_deg (glRotatef acisi) TAM SAYIM (2^32).
   Uretilen C'deki GERCEK yerel islev (L_canvas_dab_pure__dab_angle_deg, tests/proofs/gen_names.py adi) her float bit
   deseninde cagrilir ve denetlenir:
     (1) |sonuc| < 360 (NaN degil: karsilastirma NaN'de yanlis) her girdide;
     (2) sonlu a -> sonuc, isaretli fmodf(|a|, 360) ile BIT BIT ayni (a < 0 ise 0 - r: -0 yerine +0);
     (3) NaN / +-inf -> +0 (bitleri 0; glRotatef cagrilmaz).
   libm fmodf yalniz kehanettir (kesin islem: fmod sonucu her zaman temsil edilebilir; glibc kesin hesaplar).
   16 is parcacigi; son satir `dab_angle_tests: total=N fail=K`. */
#include "canvas_dab_pure_dats.c"
#include "mp_names.h"
#include <pthread.h>
#include <stdint.h>

#define NT 16

struct job { uint64_t lo, hi, bad, nonfinite; uint32_t first_bad; };

static uint32_t fbits(float f) { uint32_t b; memcpy(&b, &f, 4); return b; }

static void *run(void *p) {
  struct job *j = p;
  for (uint64_t u = j->lo; u < j->hi; u++) {
    uint32_t b = (uint32_t)u;
    float a;
    memcpy(&a, &b, 4);
    float g = L_canvas_dab_pure__dab_angle_deg(a);
    float ref;
    if (!isfinite(a)) {
      j->nonfinite++;
      ref = 0.0f;
    } else {
      float r = fmodf(fabsf(a), 360.0f);
      ref = a < 0.0f ? 0.0f - r : r;
    }
    if (fbits(g) != fbits(ref) || !(g > -360.0f && g < 360.0f)) {
      if (j->bad++ == 0) j->first_bad = b;
    }
  }
  return NULL;
}

int main(void) {
  pthread_t th[NT];
  struct job jb[NT];
  const uint64_t n = 1ull << 32, ch = n / NT;
  for (int t = 0; t < NT; t++) {
    jb[t] = (struct job){t * ch, t == NT - 1 ? n : (t + 1) * ch, 0, 0, 0};
    pthread_create(&th[t], NULL, run, &jb[t]);
  }
  uint64_t bad = 0, nonfinite = 0;
  for (int t = 0; t < NT; t++) {
    pthread_join(th[t], NULL);
    if (jb[t].bad && !bad) {
      float a, g;
      memcpy(&a, &jb[t].first_bad, 4);
      g = L_canvas_dab_pure__dab_angle_deg(a);
      printf("FAIL dab_angle_deg(%a) = %a\n", a, g);
    }
    bad += jb[t].bad;
    nonfinite += jb[t].nonfinite;
  }
  int fail = 0;
  if (bad) fail++, printf("FAIL dab_angle_deg tam sayim: %llu girdi yanlis\n", (unsigned long long)bad);
  else printf("ok   dab_angle_deg tam sayim: 2^32 girdi, sonlu -> isaretli fmodf(|a|, 360) bit bit, %llu NaN/+-inf -> +0, |.| < 360\n",
              (unsigned long long)nonfinite);
  if (nonfinite != (1ull << 24)) fail++, printf("FAIL NaN/+-inf girdi sayisi %llu (2^24 beklenir)\n", (unsigned long long)nonfinite);
  static const float ex[][2] = {{45.0f, 45.0f}, {90.0f, 90.0f}, {-405.0f, -45.0f}, {720.0f, 0.0f}, {359.5f, 359.5f}};
  for (unsigned i = 0; i < sizeof ex / sizeof ex[0]; i++) {
    float g = L_canvas_dab_pure__dab_angle_deg(ex[i][0]);
    if (fbits(g) != fbits(ex[i][1])) fail++, printf("FAIL ornek %g -> %g (%g beklenir)\n", ex[i][0], g, ex[i][1]);
  }
  fprintf(stderr, "dab_angle_tests: total=%u fail=%d\n", 2u + (unsigned)(sizeof ex / sizeof ex[0]), fail);
  return fail != 0;
}
