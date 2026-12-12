/* tests/fmath/fmath_main.c
 * sys/fmath portlarinin kapsamli testi: her tek argumanli port TUM 2^32 binary32 girdide host libm ile bit bit
 * (NaN yukleri dahil) karsilastirilir. Referans glibc 2.42'nin x86-64-v3 (FMA + AVX2) ifunc koludur; host farkliysa
 * test BASARISIZ olur (sessiz atlama yok). libm islevleri volatile isaretci uzerinden cagrilir: derleyici floorf/fabsf'i
 * satir ici komuta cevirip libm'i atlayamaz.
 * Kabul edilen fark (kullanici karari): fm_fabsf isaret biti 1 olan NaN'i oldugu gibi dondurur (libm isareti temizler);
 * bu girdiler ayri sayilir ve sayilari tam 2^23 - 1 olmalidir. Diger her fark hatadir.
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

typedef float (*fn1)(float);
static fn1 volatile ref_fabsf = fabsf;
static fn1 volatile ref_floorf = floorf;
static fn1 volatile ref_expf = expf;
static fn1 volatile ref_sqrtf = sqrtf;

#define NTHREADS 16

struct job {
  fn1 port, ref;
  int nan_sign_ok; /* fabsf: isaretli NaN'de kabul edilen fark */
  uint32_t lo;
  uint64_t n;
  uint64_t bad, accepted;
  uint32_t first;
  int have;
};

static uint32_t bits(float f) { uint32_t u; memcpy(&u, &f, 4); return u; }
static float fbits(uint32_t u) { float f; memcpy(&f, &u, 4); return f; }

static void *run(void *p) {
  struct job *j = p;
  fn1 ref = j->ref;
  for (uint64_t k = 0; k < j->n; k++) {
    uint32_t u = j->lo + (uint32_t)k;
    float x = fbits(u);
    uint32_t a = bits(j->port(x)), r = bits(ref(x));
    if (a == r) continue;
    if (j->nan_sign_ok && isnan(x) && (u >> 31) && a == u) { j->accepted++; continue; }
    j->bad++;
    if (!j->have) { j->have = 1; j->first = u; }
  }
  return NULL;
}

static int check(const char *name, fn1 port, fn1 ref, int nan_sign_ok, uint64_t want_accepted) {
  pthread_t th[NTHREADS];
  struct job jb[NTHREADS];
  uint64_t chunk = (UINT64_C(1) << 32) / NTHREADS;
  for (int t = 0; t < NTHREADS; t++) {
    memset(&jb[t], 0, sizeof jb[t]);
    jb[t].port = port; jb[t].ref = ref; jb[t].nan_sign_ok = nan_sign_ok;
    jb[t].lo = (uint32_t)(chunk * (uint64_t)t); jb[t].n = chunk;
    pthread_create(&th[t], NULL, run, &jb[t]);
  }
  uint64_t bad = 0, acc = 0; int have = 0; uint32_t first = 0;
  for (int t = 0; t < NTHREADS; t++) {
    pthread_join(th[t], NULL);
    bad += jb[t].bad; acc += jb[t].accepted;
    if (jb[t].have && !have) { have = 1; first = jb[t].first; }
  }
  int ok = bad == 0 && acc == want_accepted;
  printf("%s %-9s inputs=4294967296 mismatches=%llu accepted_nan_sign=%llu (beklenen %llu)\n", ok ? "ok  " : "FAIL", name,
         (unsigned long long)bad, (unsigned long long)acc, (unsigned long long)want_accepted);
  if (have) {
    float x = fbits(first);
    printf("     ilk fark: girdi %08x (%a) port %08x libm %08x\n", first, x, bits(port(x)), bits(ref(x)));
  }
  return ok;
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
  total++; fail += !check("fm_fabsf", t_fm_fabsf, ref_fabsf, 1, (UINT64_C(1) << 23) - 1);
  total++; fail += !check("fm_floorf", t_fm_floorf, ref_floorf, 0, 0);
  total++; fail += !check("fm_expf", t_fm_expf, ref_expf, 0, 0);
  total++; fail += !check("fm_sqrtf", t_fm_sqrtf, ref_sqrtf, 0, 0);
  fprintf(stderr, "fmath_tests: total=%d fail=%d\n", total, fail);
  return fail != 0;
}
