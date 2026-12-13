/* tests/fmath/fmath_main.c
 * sys/fmath portlarinin testi: host libm ile bit bit (NaN yukleri dahil) karsilastirma. Referans glibc 2.42'nin x86-64-v3
 * (FMA + AVX2) ifunc koludur; host farkliysa test BASARISIZ olur (sessiz atlama yok). libm islevleri volatile isaretci
 * uzerinden cagrilir: derleyici floorf/fabsf/sqrtf'i satir ici komuta cevirip libm'i atlayamaz.
 *   tek argumanli, alansiz: fm_fabsf, fm_floorf, fm_expf, fm_sqrtf -- TUM 2^32 girdi
 *   fm_logf (alan: x >= 0, -0, +inf, NaN) -- alandaki TUM girdiler (2^31 + 2^23 civari)
 *   fm_hypotf (alansiz), fm_fmodf (alan: x >= 0 / -0 / +inf / NaN, y > 0 / +inf / NaN) -- yogun kenar kumeleri (her us x
 *     birden cok anlamli, ozel degerler, alt normaller) capraz carpimi + en az 10^9 rastgele cift
 * Kabul edilen farklar (kullanici karari): fm_fabsf isaret biti 1 olan NaN'i korur (tam 2^23 - 1 girdi); fm_hypotf bir
 * arguman +-inf, digeri sinyal NaN iken +inf dondurur (libm NaN). Diger her fark hatadir.
 * Son satir (stderr): `fmath_tests: total=N fail=F`. */
#include <gnu/libc-version.h>
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

float t_fm_fabsf(float);
float t_fm_floorf(float);
float t_fm_expf(float);
float t_fm_sqrtf(float);
float t_fm_logf(float);
float t_fm_fmodf(float, float);
float t_fm_hypotf(float, float);

typedef float (*fn1)(float);
typedef float (*fn2)(float, float);
static fn1 volatile ref_fabsf = fabsf;
static fn1 volatile ref_floorf = floorf;
static fn1 volatile ref_expf = expf;
static fn1 volatile ref_sqrtf = sqrtf;
static fn1 volatile ref_logf = logf;
static fn2 volatile ref_fmodf = fmodf;
static fn2 volatile ref_hypotf = hypotf;

#define NTHREADS 16

static uint32_t bits(float f) { uint32_t u; memcpy(&u, &f, 4); return u; }
static float fbits(uint32_t u) { float f; memcpy(&f, &u, 4); return f; }
static int is_nan_bits(uint32_t u) { return (u & 0x7fffffffu) > 0x7f800000u; }
static int is_snan_bits(uint32_t u) { return is_nan_bits(u) && !(u & 0x00400000u); }
static int is_inf_bits(uint32_t u) { return (u & 0x7fffffffu) == 0x7f800000u; }

/* ---- tek argumanli: girdi araligi [lo, lo + n) ---- */
enum { ACC_NONE, ACC_FABS_NAN_SIGN };
struct job1 {
  fn1 port, ref;
  int acc;
  uint64_t lo, n;
  uint64_t bad, accepted;
  uint32_t first;
  int have;
};

static void *run1(void *p) {
  struct job1 *j = p;
  for (uint64_t k = 0; k < j->n; k++) {
    uint32_t u = (uint32_t)(j->lo + k);
    float x = fbits(u);
    uint32_t a = bits(j->port(x));
    uint32_t r = bits(j->ref(x));
    if (a == r) continue;
    if (j->acc == ACC_FABS_NAN_SIGN && is_nan_bits(u) && (u >> 31) && a == u) { j->accepted++; continue; }
    j->bad++;
    if (!j->have) { j->have = 1; j->first = u; }
  }
  return NULL;
}

/* [lo, hi] kapali araliklari (en cok 3) */
static int check1(const char *name, fn1 port, fn1 ref, int acc, uint64_t want_accepted, const uint64_t (*rng)[2], int nr) {
  uint64_t bad = 0, acc_n = 0, total = 0; int have = 0; uint32_t first = 0;
  for (int q = 0; q < nr; q++) {
    pthread_t th[NTHREADS];
    struct job1 jb[NTHREADS];
    uint64_t len = rng[q][1] - rng[q][0] + 1, chunk = (len + NTHREADS - 1) / NTHREADS;
    total += len;
    for (int t = 0; t < NTHREADS; t++) {
      memset(&jb[t], 0, sizeof jb[t]);
      jb[t].port = port; jb[t].ref = ref; jb[t].acc = acc;
      jb[t].lo = rng[q][0] + chunk * (uint64_t)t;
      uint64_t end = jb[t].lo + chunk; if (end > rng[q][1] + 1) end = rng[q][1] + 1;
      jb[t].n = jb[t].lo < end ? end - jb[t].lo : 0;
      pthread_create(&th[t], NULL, run1, &jb[t]);
    }
    for (int t = 0; t < NTHREADS; t++) {
      pthread_join(th[t], NULL);
      bad += jb[t].bad; acc_n += jb[t].accepted;
      if (jb[t].have && !have) { have = 1; first = jb[t].first; }
    }
  }
  int ok = bad == 0 && acc_n == want_accepted;
  printf("%s %-10s inputs=%llu mismatches=%llu accepted=%llu (beklenen %llu)\n", ok ? "ok  " : "FAIL", name,
         (unsigned long long)total, (unsigned long long)bad, (unsigned long long)acc_n, (unsigned long long)want_accepted);
  if (have) {
    float x = fbits(first);
    printf("     ilk fark: girdi %08x (%a) port %08x libm %08x\n", first, x, bits(port(x)), ref ? bits(ref(x)) : 0u);
  }
  return ok;
}

/* ---- iki argumanli ---- */
static uint64_t sm_next(uint64_t *s) {
  uint64_t z = (*s += 0x9e3779b97f4a7c15ull);
  z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ull; z = (z ^ (z >> 27)) * 0x94d049bb133111ebull;
  return z ^ (z >> 31);
}

enum { DOM_ALL, DOM_FMOD };
/* fmodf alani: x >= 0 (-0 dahil) / +inf / NaN (her isaret); y > 0 / +inf / NaN (her isaret) */
static uint32_t dom_x(uint32_t u) { return is_nan_bits(u) ? u : (u == 0x80000000u ? u : (u & 0x7fffffffu)); }
static uint32_t dom_y(uint32_t u) {
  if (is_nan_bits(u)) return u;
  u &= 0x7fffffffu;
  return u ? u : 1u;
}

static uint32_t *ex, *ey; static uint64_t nex, ney;

struct job2 {
  fn2 port, ref;
  int dom, hyp;
  uint64_t lo, n, seed;
  int random;
  uint64_t bad, accepted;
  uint32_t fx, fy;
  int have;
};

static void *run2(void *p) {
  struct job2 *j = p;
  uint64_t s = j->seed;
  for (uint64_t k = 0; k < j->n; k++) {
    uint32_t ux, uy;
    if (j->random) { uint64_t r = sm_next(&s); ux = (uint32_t)r; uy = (uint32_t)(r >> 32); }
    else { uint64_t idx = j->lo + k; ux = ex[idx / ney]; uy = ey[idx % ney]; }
    if (j->dom == DOM_FMOD) { ux = dom_x(ux); uy = dom_y(uy); }
    float x = fbits(ux), y = fbits(uy);
    uint32_t a = bits(j->port(x, y)), r = bits(j->ref(x, y));
    if (a == r) continue;
    if (j->hyp && a == 0x7f800000u && ((is_inf_bits(ux) && is_snan_bits(uy)) || (is_inf_bits(uy) && is_snan_bits(ux)))) {
      j->accepted++; continue;
    }
    j->bad++;
    if (!j->have) { j->have = 1; j->fx = ux; j->fy = uy; }
  }
  return NULL;
}

static int check2(const char *name, fn2 port, fn2 ref, int dom, int hyp, uint64_t nrand) {
  uint64_t bad = 0, acc_n = 0; int have = 0; uint32_t fx = 0, fy = 0;
  uint64_t ngrid = nex * ney;
  for (int pass = 0; pass < 2; pass++) {
    pthread_t th[NTHREADS];
    struct job2 jb[NTHREADS];
    uint64_t len = pass == 0 ? ngrid : nrand, chunk = (len + NTHREADS - 1) / NTHREADS;
    for (int t = 0; t < NTHREADS; t++) {
      memset(&jb[t], 0, sizeof jb[t]);
      jb[t].port = port; jb[t].ref = ref; jb[t].dom = dom; jb[t].hyp = hyp; jb[t].random = pass;
      jb[t].lo = chunk * (uint64_t)t;
      uint64_t end = jb[t].lo + chunk; if (end > len) end = len;
      jb[t].n = jb[t].lo < end ? end - jb[t].lo : 0;
      jb[t].seed = 0x5eed0000ull + (uint64_t)t * 7919u + (uint64_t)dom * 104729u;
      pthread_create(&th[t], NULL, run2, &jb[t]);
    }
    for (int t = 0; t < NTHREADS; t++) {
      pthread_join(th[t], NULL);
      bad += jb[t].bad; acc_n += jb[t].accepted;
      if (jb[t].have && !have) { have = 1; fx = jb[t].fx; fy = jb[t].fy; }
    }
  }
  int ok = bad == 0;
  printf("%s %-10s grid=%llu random=%llu mismatches=%llu accepted_inf_snan=%llu\n", ok ? "ok  " : "FAIL", name,
         (unsigned long long)ngrid, (unsigned long long)nrand, (unsigned long long)bad, (unsigned long long)acc_n);
  if (have) {
    float x = fbits(fx), y = fbits(fy);
    printf("     ilk fark: x %08x (%a) y %08x (%a) port %08x libm %08x\n", fx, x, fy, y, bits(port(x, y)), bits(ref(x, y)));
  }
  return ok;
}

/* Kenar kumesi: her us (0..255) icin anlamli ornekleri (0, 1, 2, ortalar, en buyuk ve kom.), iki isaret, artik ozel
 * degerler (+-0, +-inf, sessiz/sinyal NaN'ler iki isaretle). mant_n: us basina anlamli sayisi. */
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

int main(void) {
  const char *v = gnu_get_libc_version();
  __builtin_cpu_init();
  if (strcmp(v, "2.42") != 0 || !__builtin_cpu_supports("fma") || !__builtin_cpu_supports("avx2")) {
    printf("FAIL host referans degil: glibc %s, fma=%d, avx2=%d (beklenen glibc 2.42 x86-64-v3 FMA ifunc kolu)\n", v,
           !!__builtin_cpu_supports("fma"), !!__builtin_cpu_supports("avx2"));
    fprintf(stderr, "fmath_tests: total=1 fail=1\n");
    return 1;
  }
  int total = 0, fail = 0;
  static const uint64_t all[1][2] = {{0, 0xffffffffull}};
  /* logf alani: +0 .. +inf, -0, NaN'ler (iki isaret) */
  static const uint64_t logdom[3][2] = {{0x00000000ull, 0x7fffffffull}, {0x80000000ull, 0x80000000ull},
                                        {0xff800001ull, 0xffffffffull}};
  total++; fail += !check1("fm_fabsf", t_fm_fabsf, ref_fabsf, ACC_FABS_NAN_SIGN, (UINT64_C(1) << 23) - 1, all, 1);
  total++; fail += !check1("fm_floorf", t_fm_floorf, ref_floorf, ACC_NONE, 0, all, 1);
  total++; fail += !check1("fm_expf", t_fm_expf, ref_expf, ACC_NONE, 0, all, 1);
  total++; fail += !check1("fm_sqrtf", t_fm_sqrtf, ref_sqrtf, ACC_NONE, 0, all, 1);
  total++; fail += !check1("fm_logf", t_fm_logf, ref_logf, ACC_NONE, 0, logdom, 3);

  static uint32_t bx[140000], by[20000];
  ex = bx; ey = by;
  nex = build_edges(bx, 256);    /* 18 + 255 * 256 * 2 */
  ney = build_edges(by, 32);     /* 18 + 255 * 32 * 2 */
  total++; fail += !check2("fm_hypotf", t_fm_hypotf, ref_hypotf, DOM_ALL, 1, UINT64_C(1000000000));
  total++; fail += !check2("fm_fmodf", t_fm_fmodf, ref_fmodf, DOM_FMOD, 0, UINT64_C(1000000000));
  fprintf(stderr, "fmath_tests: total=%d fail=%d\n", total, fail);
  return fail != 0;
}
