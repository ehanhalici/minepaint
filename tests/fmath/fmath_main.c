/* tests/fmath/fmath_main.c
 * sys/fmath islevlerinin MATEMATIKSEL DOGRULUK testi. Referans MPFR'dir (libm DEGIL): her sonuc gercek degerin binary32'ye
 * en yakina-cifte yuvarlanmisi olmali (mpfr 24 bit, emin -148 / emax 128, RNDN + mpfr_subnormalize; alt normaller ve
 * tasma dahil). NaN beklenen yerde sonuc NaN olmali (yuk serbest); diger her sonuc bit bit esit (+-0 isareti dahil).
 * Iki kip: --full (asagidaki kapsam) ve varsayilan HIZLI kip (verify.sh): tek degiskenlilerde her 257. girdi + her usun
 * sinir anlamlilari (0, 1, 2, en buyuk - 1, en buyuk; iki isaret) ve ozel degerler; iki degiskenlilerde kucuk kenar
 * kumesi capraz carpimi ve 10^7 rastgele; powf_unit'te x adimi 257, yogun y basina 256 ornek x. Ayni denetim, daha az girdi.
 *   fm_fabsf  TUM 2^32: NaN olmayan x icin bitler x & 0x7fffffff (tam |x|); NaN -> NaN (isaret belirsiz)
 *   fm_floorf TUM 2^32: mpfr_floor (kesin); NaN -> NaN
 *   fm_sqrtf  TUM 2^32: mpfr_sqrt (IEEE dogru yuvarlanmis karekok)
 *   fm_expf   TUM 2^32: mpfr_exp
 *   fm_logf   alandaki TUM girdiler (+0 .. +inf, -0, NaN'ler): mpfr_log
 *   fm_hypotf (alansiz): yogun kenar kumesi capraz carpimi + 10^9 rastgele + 10^9 hedefli zor durum (x^2 + y^2 bir float
 *             orta noktasinin karesine yakin): mpfr_hypot (IEEE: +-inf, NaN'e baskin)
 *   fm_fmodf  (alan: x >= 0 / -0 / +inf / NaN, y > 0 / +inf / NaN): kenar kumesi capraz carpimi + 10^9 rastgele: mpfr_fmod
 *   powf_unit (alan: x, y in [0, 1], -0, NaN; SADIK, dogru yuvarlama degil): sonuc mpfr_pow'un RNDD ya da RNDU
 *             yuvarlamasina bit bit esit (gercek degeri kusatan iki float'tan biri, < 1 ulp; kesin sonuclarda ikisi ayni),
 *             NaN beklenen yerde NaN. RNDN'den farkli sonuclar ayrica sayilir (bilgi: cr_fark). (a) TUM x in [0, 1]
 *             (2^30 + 1 deger, -0 ve NaN'ler) x y in {1, 1/2, 1/3, 1/4} (FMATH_POW_K=n ile y = 1/k, k = 1..n; uzun kosu);
 *             (b) yogun y kumesi (y = 1/k, k = 1..4096; (0, 1]'in her usu x 64 anlamli; 0, 1, NaN) x her y icin 2^14
 *             rastgele x + kenar x'ler (0, en kucuk alt normal, 1 - ulp, 1 ...); (c) 10^9 rastgele alan cifti
 *   aci tablolari (canvas/dab_pure.dats fan_cos/fan_sin, ui/layout.dats circle_cos/circle_sin; run.sh kaynaktan
 *             cikarir, trig_tables.h): her giris (76) gercek cos/sin(2 pi i / N)'nin RN binary32'si (MPFR 320 bit,
 *             +-2^-260 araliginin iki ucu ayni float'a yuvarlanmali; gercek degeri 0 olanlarda giris 0)
 * Son satir (stderr): `fmath_tests: total=N fail=F`. */
#include <mpfr.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

float t_fm_fabsf(float);
float t_fm_floorf(float);
float t_fm_expf(float);
float t_fm_sqrtf(float);
float t_fm_logf(float);
float t_fm_fmodf(float, float);
float t_fm_hypotf(float, float);
float t_powf_unit(float, float);

#define NT 16

static uint32_t bits(float f) { uint32_t u; memcpy(&u, &f, 4); return u; }
static float fbits(uint32_t u) { float f; memcpy(&f, &u, 4); return f; }
static int isnanb(uint32_t u) { return (u & 0x7fffffffu) > 0x7f800000u; }
/* esit: ayni bitler ya da ikisi de NaN */
static int same(uint32_t a, uint32_t r) { return a == r || (isnanb(a) && isnanb(r)); }

/* ---- MPFR referansi (is parcacigina ozel degiskenler) ---- */
typedef int (*mf1)(mpfr_ptr, mpfr_srcptr, mpfr_rnd_t);
typedef int (*mf2)(mpfr_ptr, mpfr_srcptr, mpfr_srcptr, mpfr_rnd_t);
static __thread mpfr_t A, B, R;
static __thread int inited;
static void tinit(void) {
  if (inited) return;
  inited = 1;
  mpfr_set_emin(-148);
  mpfr_set_emax(128);
  mpfr_init2(A, 24); mpfr_init2(B, 24); mpfr_init2(R, 24);
}
static float ref1(mf1 f, float x) {
  tinit();
  mpfr_set_flt(A, x, MPFR_RNDN);
  int i = f(R, A, MPFR_RNDN);
  i = mpfr_subnormalize(R, i, MPFR_RNDN);
  return mpfr_get_flt(R, MPFR_RNDN);
}
static float ref2(mf2 f, float x, float y) {
  tinit();
  mpfr_set_flt(A, x, MPFR_RNDN); mpfr_set_flt(B, y, MPFR_RNDN);
  int i = f(R, A, B, MPFR_RNDN);
  i = mpfr_subnormalize(R, i, MPFR_RNDN);
  return mpfr_get_flt(R, MPFR_RNDN);
}
static float ref2r(mf2 f, float x, float y, mpfr_rnd_t d) {
  tinit();
  mpfr_set_flt(A, x, MPFR_RNDN); mpfr_set_flt(B, y, MPFR_RNDN);
  int i = f(R, A, B, d);
  i = mpfr_subnormalize(R, i, d);
  return mpfr_get_flt(R, d);
}
/* powf_unit sadik mi: NaN beklenen yerde NaN; degilse sonuc RD ya da RU (bit bit). RNDN'den farki g_powcr sayar. */
static unsigned long long g_powcr;
static int pow_faithful(float x, float y, float r) {
  uint32_t ur = bits(r), un = bits(ref2(mpfr_pow, x, y));
  if (isnanb(un)) return isnanb(ur);
  if (ur != un) __atomic_add_fetch(&g_powcr, 1, __ATOMIC_RELAXED);
  return ur == bits(ref2r(mpfr_pow, x, y, MPFR_RNDD)) || ur == bits(ref2r(mpfr_pow, x, y, MPFR_RNDU));
}
static int m_floor(mpfr_ptr r, mpfr_srcptr a, mpfr_rnd_t d) { (void)d; return mpfr_floor(r, a); }

/* ---- tek degiskenli: [lo, hi] araliklari ---- */
enum { REF_MPFR, REF_ABS };
struct j1 { float (*p)(float); mf1 f; int kind; uint64_t lo, n, bad; uint32_t first; };
static uint64_t g_stride = 1;
static int one1(struct j1 *j, uint32_t u) {
  float x = fbits(u);
  uint32_t a = bits(j->p(x));
  if (j->kind == REF_ABS) return isnanb(u) ? isnanb(a) : a == (u & 0x7fffffffu);
  return same(a, bits(ref1(j->f, x)));
}
static void *run1(void *v) {
  struct j1 *j = v;
  for (uint64_t k = 0; k < j->n; k += g_stride) {
    uint32_t u = (uint32_t)(j->lo + k);
    if (!one1(j, u)) { if (!j->bad) j->first = u; j->bad++; }
  }
  return NULL;
}
static int check1(const char *name, float (*p)(float), mf1 f, int kind, const uint64_t (*rng)[2], int nr) {
  uint64_t bad = 0, total = 0; uint32_t first = 0;
  for (int q = 0; q < nr; q++) {
    pthread_t th[NT]; struct j1 jb[NT];
    uint64_t len = rng[q][1] - rng[q][0] + 1, ch = (len + NT - 1) / NT;
    ch = (ch + g_stride - 1) / g_stride * g_stride;
    total += (len + g_stride - 1) / g_stride;
    for (int t = 0; t < NT; t++) {
      memset(&jb[t], 0, sizeof jb[t]);
      jb[t].p = p; jb[t].f = f; jb[t].kind = kind; jb[t].lo = rng[q][0] + ch * (uint64_t)t;
      uint64_t e = jb[t].lo + ch; if (e > rng[q][1] + 1) e = rng[q][1] + 1;
      jb[t].n = jb[t].lo < e ? e - jb[t].lo : 0;
      pthread_create(&th[t], NULL, run1, &jb[t]);
    }
    for (int t = 0; t < NT; t++) {
      pthread_join(th[t], NULL);
      if (jb[t].bad && !bad) first = jb[t].first;
      bad += jb[t].bad;
    }
  }
  if (g_stride > 1) { /* hizli kip: her usun sinir anlamlilari, iki isaret (araliktakiler) */
    struct j1 jj; memset(&jj, 0, sizeof jj); jj.p = p; jj.f = f; jj.kind = kind;
    static const uint32_t mt[] = {0, 1, 2, 0x400000u, 0x7ffffeu, 0x7fffffu};
    for (uint32_t e = 0; e < 256; e++)
      for (unsigned m = 0; m < sizeof mt / sizeof mt[0]; m++)
        for (uint32_t sg = 0; sg < 2; sg++) {
          uint32_t u = (sg << 31) | (e << 23) | mt[m];
          int in = 0;
          for (int q = 0; q < nr; q++) in |= u >= rng[q][0] && u <= rng[q][1];
          if (!in) continue;
          total++;
          if (!one1(&jj, u)) { if (!jj.bad && !bad) first = u; jj.bad++; }
        }
    bad += jj.bad;
  }
  printf("%s %-10s inputs=%llu mismatches=%llu\n", bad ? "FAIL" : "ok  ", name, (unsigned long long)total,
         (unsigned long long)bad);
  if (bad) {
    float x = fbits(first);
    printf("     ilk fark: x %08x (%a) sonuc %a beklenen %a\n", first, x, p(x),
           kind == REF_ABS ? fbits(first & 0x7fffffffu) : ref1(f, x));
  }
  return bad == 0;
}

/* ---- iki degiskenli ---- */
static uint64_t sm(uint64_t *s) {
  uint64_t z = (*s += 0x9e3779b97f4a7c15ull);
  z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ull; z = (z ^ (z >> 27)) * 0x94d049bb133111ebull;
  return z ^ (z >> 31);
}
enum { DOM_ALL, DOM_FMOD, DOM_POW };
/* fmodf alani: x >= 0 (-0 dahil) / +inf / NaN; y > 0 / +inf / NaN */
static uint32_t fmod_x(uint32_t u) { return isnanb(u) ? u : (u == 0x80000000u ? u : (u & 0x7fffffffu)); }
static uint32_t fmod_y(uint32_t u) { if (isnanb(u)) return u; u &= 0x7fffffffu; return u ? u : 1u; }
/* powf alani: [0, 1], -0, NaN (her isaret); rastgele kelime -> alan (NaN'ler ~2^-8 olasilikla) */
static uint32_t pow_d(uint32_t u) {
  if ((u >> 24) == 0xff) return 0x7fc00000u | (u & 0x803fffffu);
  if ((u >> 24) == 0xfe) return 0x80000000u;
  return u % 0x3f800001u;
}

#include "trig_tables.h"
static int check_trig(void) {
  mpfr_t t, c, e; int bad = 0, n = (int)(sizeof TRIG / sizeof TRIG[0]);
  mpfr_inits2(320, t, c, e, (mpfr_ptr)0);
  for (int k = 0; k < n; k++) {
    mpfr_const_pi(t, MPFR_RNDN); mpfr_mul_ui(t, t, 2u * (unsigned)TRIG[k].i, MPFR_RNDN); mpfr_div_ui(t, t, (unsigned)TRIG[k].n, MPFR_RNDN);
    if (TRIG[k].is_cos) mpfr_cos(c, t, MPFR_RNDN); else mpfr_sin(c, t, MPFR_RNDN);
    float want;
    mpfr_set_ui_2exp(e, 1, -200, MPFR_RNDN);
    if (mpfr_cmpabs(c, e) < 0) want = 0.0f; /* gercek deger 0 (cos(pi/2), sin(pi) ...): 320 bitte artik */
    else {
      mpfr_set_ui_2exp(e, 1, -260, MPFR_RNDN);
      mpfr_sub(e, c, e, MPFR_RNDN); float lo = mpfr_get_flt(e, MPFR_RNDN);
      mpfr_set_ui_2exp(e, 1, -260, MPFR_RNDN);
      mpfr_add(e, c, e, MPFR_RNDN); float hi = mpfr_get_flt(e, MPFR_RNDN);
      if (bits(lo) != bits(hi)) { bad++; printf("     yuvarlama kararsiz: N %d i %d\n", TRIG[k].n, TRIG[k].i); continue; }
      want = lo;
    }
    if (bits(TRIG[k].v) != bits(want)) {
      bad++; printf("     fark: %s N %d i %d tablo %a gercek RN %a\n", TRIG[k].is_cos ? "cos" : "sin", TRIG[k].n, TRIG[k].i,
                    TRIG[k].v, want);
    }
  }
  mpfr_clears(t, c, e, (mpfr_ptr)0);
  printf("%s %-10s entries=%d mismatches=%d\n", bad ? "FAIL" : "ok  ", "aci_tablo", n, bad);
  return bad == 0;
}

static uint32_t *ex, *ey; static uint64_t nex, ney;
enum { SRC_GRID, SRC_RAND, SRC_HARD };
struct j2 { float (*p)(float, float); mf2 f; int dom, src; uint64_t lo, n, seed, bad, tried; uint32_t fx, fy; };
static void one2(struct j2 *j, uint32_t ux, uint32_t uy) {
  float x = fbits(ux), y = fbits(uy);
  j->tried++;
  int ok = j->dom == DOM_POW ? pow_faithful(x, y, j->p(x, y)) : same(bits(j->p(x, y)), bits(ref2(j->f, x, y)));
  if (!ok) { if (!j->bad) { j->fx = ux; j->fy = uy; } j->bad++; }
}
/* hypot zor durum: m = x + (2 i + 1) / 2 ulp(x) (orta nokta) ya da [x, sqrt2 x] icinde rastgele orta nokta;
   y ~ sqrt(m^2 - x^2) ve +-2 komsusu (x^2 + y^2 ~ m^2). Uzun double yalniz aday uretir, karar MPFR'indir. */
static void hard_hypot(struct j2 *j, uint64_t r, int mode) {
  uint32_t ux = (uint32_t)r & 0x7f7fffffu;
  float x = fbits(ux);
  if (x == 0.0f) return;
  float xn = fbits(ux + 1u);
  long double m;
  if (mode == 0) {
    int i = (int)((r >> 32) & 0xffff) & ((1 << ((r >> 48) & 15)) - 1);
    m = (long double)x + (2.0L * i + 1.0L) * 0.5L * ((long double)xn - (long double)x);
  } else {
    long double t = 1.0L + 0.41421356L * (long double)((r >> 32) & 0xffffffu) / 16777216.0L;
    float mf = (float)((long double)x * t);
    if (!(mf < 3.0e38f)) return;
    m = (long double)mf + 0.5L * ((long double)fbits(bits(mf) + 1u) - (long double)mf);
  }
  if (!(m < 3.4e38L)) return;
  long double yy = m * m - (long double)x * (long double)x;
  if (!(yy > 0.0L)) return;
  long double ys = yy, g = yy > 1.0L ? yy : 1.0L; /* Newton karekok (libm'siz) */
  for (int k = 0; k < 200 && g > 0.0L; k++) { long double ng = 0.5L * (g + ys / g); if (ng == g) break; g = ng; }
  uint32_t uy0 = bits((float)g);
  for (int d = -2; d <= 2; d++) {
    uint32_t uy = uy0 + (uint32_t)d;
    if ((uy & 0x7fffffffu) >= 0x7f800000u) continue;
    one2(j, ux, uy);
  }
}
static void *run2(void *v) {
  struct j2 *j = v; uint64_t s = j->seed;
  for (uint64_t k = 0; k < j->n; k++) {
    uint32_t ux, uy;
    if (j->src == SRC_HARD) { hard_hypot(j, sm(&s), (int)(k & 1)); continue; }
    if (j->src == SRC_RAND) { uint64_t r = sm(&s); ux = (uint32_t)r; uy = (uint32_t)(r >> 32); }
    else { uint64_t i = j->lo + k; ux = ex[i / ney]; uy = ey[i % ney]; }
    if (j->dom == DOM_FMOD) { ux = fmod_x(ux); uy = fmod_y(uy); }
    if (j->dom == DOM_POW) { ux = pow_d(ux); uy = pow_d(uy); }
    one2(j, ux, uy);
  }
  return NULL;
}
static int check2(const char *name, float (*p)(float, float), mf2 f, int dom, int src, uint64_t len) {
  pthread_t th[NT]; struct j2 jb[NT]; uint64_t bad = 0, tried = 0, ch = (len + NT - 1) / NT; uint32_t fx = 0, fy = 0;
  for (int t = 0; t < NT; t++) {
    memset(&jb[t], 0, sizeof jb[t]);
    jb[t].p = p; jb[t].f = f; jb[t].dom = dom; jb[t].src = src; jb[t].lo = ch * (uint64_t)t;
    uint64_t e = jb[t].lo + ch; if (e > len) e = len;
    jb[t].n = jb[t].lo < e ? e - jb[t].lo : 0;
    jb[t].seed = 0x5eed0000ull + (uint64_t)t * 7919u + (uint64_t)dom * 104729u + (uint64_t)src * 15485863u;
    pthread_create(&th[t], NULL, run2, &jb[t]);
  }
  for (int t = 0; t < NT; t++) {
    pthread_join(th[t], NULL);
    if (jb[t].bad && !bad) { fx = jb[t].fx; fy = jb[t].fy; }
    bad += jb[t].bad; tried += jb[t].tried;
  }
  static const char *sn[] = {"grid", "random", "hard"};
  printf("%s %-10s %-6s pairs=%llu mismatches=%llu\n", bad ? "FAIL" : "ok  ", name, sn[src], (unsigned long long)tried,
         (unsigned long long)bad);
  if (bad) {
    float x = fbits(fx), y = fbits(fy);
    printf("     ilk fark: x %08x (%a) y %08x (%a) sonuc %a beklenen %a\n", fx, x, fy, y, p(x, y), ref2(f, x, y));
  }
  return bad == 0;
}

/* ---- powf_unit: tum x in [0, 1] (+ -0, NaN'ler) x verilen y listesi; y listesi x ornek x'ler ---- */
static const float *pys; static int pny; static uint32_t g_xstep = 1; static int g_nsamp = 16384;
struct jp { uint32_t lo, hi; int sampled; uint64_t seed, bad, tried; uint32_t fx, fy; };
static void pw1(struct jp *j, uint32_t ux, float y) {
  float x = fbits(ux);
  j->tried++;
  if (!pow_faithful(x, y, t_powf_unit(x, y))) { if (!j->bad) { j->fx = ux; j->fy = bits(y); } j->bad++; }
}
static void *runp(void *v) {
  struct jp *j = v;
  static const uint32_t xs[] = {0x00000000u, 0x80000000u, 0x00000001u, 0x00000002u, 0x007fffffu, 0x00800000u,
                                0x3f7fffffu, 0x3f800000u, 0x3f000000u, 0x3e800000u, 0x7fc00000u, 0xffc00001u, 0x7f800001u};
  if (!j->sampled) {
    for (uint32_t u = j->lo; u < j->hi; u += g_xstep)
      for (int q = 0; q < pny; q++) pw1(j, u, pys[q]);
    if (j->lo == 0)
      for (int q = 0; q < pny; q++) { pw1(j, 0x80000000u, pys[q]); pw1(j, 0x7fc00000u, pys[q]); pw1(j, 0xffc12345u, pys[q]); }
  } else {
    uint64_t s = j->seed;
    for (uint32_t q = j->lo; q < j->hi; q++) {
      float y = pys[q];
      for (unsigned i = 0; i < sizeof xs / sizeof xs[0]; i++) pw1(j, xs[i], y);
      for (int i = 0; i < g_nsamp; i++) pw1(j, (uint32_t)(sm(&s) % 0x3f800001u), y);
    }
  }
  return NULL;
}
static int checkp(const char *what, int sampled, uint32_t n) {
  pthread_t th[NT]; struct jp jb[NT]; uint64_t bad = 0, tried = 0; uint32_t fx = 0, fy = 0;
  for (int t = 0; t < NT; t++) {
    memset(&jb[t], 0, sizeof jb[t]);
    jb[t].lo = (uint32_t)((uint64_t)n * t / NT); jb[t].hi = (uint32_t)((uint64_t)n * (t + 1) / NT);
    jb[t].sampled = sampled; jb[t].seed = 0xb0b0ull + (uint64_t)t * 31337u;
    pthread_create(&th[t], NULL, runp, &jb[t]);
  }
  for (int t = 0; t < NT; t++) {
    pthread_join(th[t], NULL);
    if (jb[t].bad && !bad) { fx = jb[t].fx; fy = jb[t].fy; }
    bad += jb[t].bad; tried += jb[t].tried;
  }
  printf("%s %-10s %-6s pairs=%llu mismatches=%llu cr_fark=%llu\n", bad ? "FAIL" : "ok  ", "powf_unit", what,
         (unsigned long long)tried, (unsigned long long)bad, __atomic_exchange_n(&g_powcr, 0, __ATOMIC_RELAXED));
  if (bad)
    printf("     ilk fark: x %08x (%a) y %08x (%a) sonuc %a beklenen %a\n", fx, fbits(fx), fy, fbits(fy),
           t_powf_unit(fbits(fx), fbits(fy)), ref2(mpfr_pow, fbits(fx), fbits(fy)));
  return bad == 0;
}

/* Kenar kumesi: her us (0..254) icin anlamli ornekleri, iki isaret, artik ozel degerler. */
static uint64_t build_edges(uint32_t *out, int mant_n) {
  uint64_t n = 0;
  static const uint32_t special[] = {0x00000000u, 0x80000000u, 0x7f800000u, 0xff800000u, 0x7fc00000u, 0xffc00000u,
                                     0x7f800001u, 0xff800001u, 0x7fbfffffu, 0x7fffffffu, 0xffffffffu, 0x7fc12345u,
                                     0x3f800000u, 0xbf800000u, 0x00000001u, 0x007fffffu, 0x00800000u, 0x7f7fffffu};
  for (unsigned i = 0; i < sizeof special / sizeof special[0]; i++) out[n++] = special[i];
  for (uint32_t e = 0; e < 255; e++)
    for (int m = 0; m < mant_n; m++) {
      uint32_t mant;
      if (m == 0) mant = 0; else if (m == 1) mant = 1; else if (m == 2) mant = 0x7fffff; else if (m == 3) mant = 0x400000;
      else mant = (uint32_t)(((uint64_t)m * 0x9e3779b9u) & 0x7fffffu);
      uint32_t u = (e << 23) | mant;
      out[n++] = u; out[n++] = u | 0x80000000u;
    }
  return n;
}

int main(int argc, char **argv) {
  int total = 0, fail = 0;
  int full = argc > 1 && strcmp(argv[1], "--full") == 0;
  uint64_t nrand = full ? UINT64_C(1000000000) : UINT64_C(10000000);
  if (!full) { g_stride = 257; g_xstep = 257; g_nsamp = 256; }
  printf("fmath kip: %s\n", full ? "TAM (--full)" : "HIZLI");
  static const uint64_t all[1][2] = {{0, 0xffffffffull}};
  /* logf alani: +0 .. +inf ve pozitif NaN'ler, -0, negatif NaN'ler */
  static const uint64_t logdom[3][2] = {{0x00000000ull, 0x7fffffffull}, {0x80000000ull, 0x80000000ull},
                                        {0xff800001ull, 0xffffffffull}};
  total++; fail += !check_trig();
  total++; fail += !check1("fm_fabsf", t_fm_fabsf, NULL, REF_ABS, all, 1);
  total++; fail += !check1("fm_floorf", t_fm_floorf, m_floor, REF_MPFR, all, 1);
  total++; fail += !check1("fm_sqrtf", t_fm_sqrtf, mpfr_sqrt, REF_MPFR, all, 1);
  total++; fail += !check1("fm_expf", t_fm_expf, mpfr_exp, REF_MPFR, all, 1);
  total++; fail += !check1("fm_logf", t_fm_logf, mpfr_log, REF_MPFR, logdom, 3);

  static uint32_t bx[140000], by[20000];
  ex = bx; ey = by;
  nex = build_edges(bx, full ? 256 : 24);    /* 18 + 255 * mant_n * 2 */
  ney = build_edges(by, full ? 32 : 8);
  total++; fail += !check2("fm_hypotf", t_fm_hypotf, mpfr_hypot, DOM_ALL, SRC_GRID, nex * ney);
  total++; fail += !check2("fm_hypotf", t_fm_hypotf, mpfr_hypot, DOM_ALL, SRC_RAND, nrand);
  total++; fail += !check2("fm_hypotf", t_fm_hypotf, mpfr_hypot, DOM_ALL, SRC_HARD, full ? UINT64_C(200000000) : UINT64_C(2000000));
  total++; fail += !check2("fm_fmodf", t_fm_fmodf, mpfr_fmod, DOM_FMOD, SRC_GRID, nex * ney);
  total++; fail += !check2("fm_fmodf", t_fm_fmodf, mpfr_fmod, DOM_FMOD, SRC_RAND, nrand);

  /* powf (a): tum x in [0, 1] x y = 1/k */
  const char *ke = getenv("FMATH_POW_K");
  int kmax = ke ? atoi(ke) : 4;
  static float ya[4096];
  pny = 0;
  for (int k = 1; k <= kmax && k <= 4096; k++) ya[pny++] = 1.0f / (float)k;
  pys = ya;
  total++; fail += !checkp("all-x", 0, 0x3f800001u);
  /* powf (b): yogun y kumesi x ornek x */
  static float yb[20000];
  int nb = 0;
  for (int k = 1; k <= 4096; k++) yb[nb++] = 1.0f / (float)k;
  for (uint32_t e = 0; e < 127; e++)
    for (int m = 0; m < 64; m++) {
      uint32_t mant = m == 0 ? 0 : m == 1 ? 1 : m == 2 ? 0x7fffff : (uint32_t)(((uint64_t)m * 0x9e3779b9u) & 0x7fffffu);
      yb[nb++] = fbits((e << 23) | mant);
    }
  yb[nb++] = 0.0f; yb[nb++] = fbits(0x80000000u); yb[nb++] = 1.0f; yb[nb++] = fbits(0x7fc00000u);
  yb[nb++] = fbits(0xff800001u);
  pys = yb; pny = nb;
  total++; fail += !checkp("dense-y", 1, (uint32_t)nb);
  /* powf (c): rastgele alan ciftleri */
  total++; fail += !check2("powf_unit", t_powf_unit, mpfr_pow, DOM_POW, SRC_RAND, nrand);
  printf("     powf_unit random cr_fark=%llu\n", __atomic_exchange_n(&g_powcr, 0, __ATOMIC_RELAXED));

  fprintf(stderr, "fmath_tests: total=%d fail=%d\n", total, fail);
  return fail != 0;
}
