/* tests/proofs/cprelude.c
   src/sys/cprelude.h yardimcilari (kaynagin kendisi; proof.h onu uygulamadaki gibi en basta icerir). Dis C islevleri
   (snprintf, nanosleep, gettimeofday, fgets, getenv) burada SOZLESMELERIYLE modellenir: model govdesi sozlesmenin on
   kosulunu iddia eder ve yalniz sozlesmenin izin verdigi etkiyi yapar (sonuc belirlenimsiz). */
#include "proof.h"

/* --- C kutuphanesi sozlesme modelleri --- */
/* C11 7.21.6.5: n > 0 ise s'ye en cok n bayt yazilir; donus negatif (hata) ya da yazilmak istenen bayt sayisi. */
int snprintf(char *restrict s, size_t n, const char *restrict fmt, ...) {
  (void)fmt;
  MP_CHECK(n == 0 || __CPROVER_w_ok(s, n), "snprintf: tampon n bayt yazilabilir");
  if (n > 0) s[n - 1] = 0, s[0] = (char)(nondet_uchar() & 0x7f);
  return nondet_int();
}
/* POSIX nanosleep: 0 <= tv_nsec < 1e9 ve tv_sec >= 0 degilse EINVAL; ispat bunun hic olmadigini iddia eder. */
int nanosleep(const struct timespec *req, struct timespec *rem) {
  (void)rem;
  MP_CHECK(req->tv_nsec >= 0 && req->tv_nsec < 1000000000L, "nanosleep: 0 <= tv_nsec < 1e9");
  MP_CHECK(req->tv_sec >= 0, "nanosleep: tv_sec >= 0");
  return nondet_bool() ? 0 : -1;
}
/* POSIX gettimeofday: tv gecerli struct timeval *'dir; tz NULL. */
int gettimeofday(struct timeval *restrict tv, void *restrict tz) {
  MP_CHECK(__CPROVER_w_ok(tv, sizeof *tv), "gettimeofday: tv yazilabilir");
  MP_CHECK(tz == NULL, "gettimeofday: tz NULL");
  tv->tv_sec = nondet_long();
  tv->tv_usec = nondet_long();
  return 0;
}
/* C11 7.21.7.2: n > 0, s en az n bayt; en cok n-1 karakter + NUL ya da NULL (s'ye dokunulmus olabilir). */
char *fgets(char *restrict s, int n, FILE *restrict f) {
  (void)f;
  MP_CHECK(n > 0 && __CPROVER_w_ok(s, (size_t)n), "fgets: s en az n bayt");
  if (nondet_bool()) return NULL;
  unsigned k = nondet_uint();
  __CPROVER_assume(k < (unsigned)n);
  s[k] = 0;
  return s;
}
char *getenv(const char *name) {
  (void)name;
  return nondet_bool() ? NULL : "x";
}

/* --- Ozellikler --- */
void p_text_byte(void) { /* text_at{n,i | 0 <= i < n}(Text(n)): blok en az n bayt (B1) */
  int n = nondet_int(), i = nondet_int();
  MP_ASSUME_TYPE(n >= 1 && n <= 64 && i >= 0 && i < n);
  unsigned char *b = malloc((size_t)n);
  __CPROVER_assume(b != NULL);
  int v = mp_text_byte(b, i);
  MP_CHECK(v >= 0 && v <= 255, "mp_text_byte in [0, 255]");
  MP_END();
}

void p_text_store_last(void) { /* {n:pos}, TextRaw(n): blok en az n bayt */
  int n = nondet_int();
  MP_ASSUME_TYPE(n >= 1 && n <= 64);
  char *b = malloc((size_t)n);
  __CPROVER_assume(b != NULL);
  mp_text_store_last(b, n);
  MP_CHECK(b[n - 1] == 0, "son bayt 0");
  MP_END();
}

void p_fgets_ok(void) { /* tampon n bayt (fs_io.sats cagiran: Buf kapasitesi) */
  int n = nondet_int();
  MP_ASSUME_TYPE(n >= 1 && n <= 64);
  char *b = malloc((size_t)n);
  __CPROVER_assume(b != NULL);
  int r = mp_fgets_ok(b, n, stdin);
  MP_CHECK(r == 0 || r == 1, "mp_fgets_ok 0/1");
  MP_END();
}

void p_gettimeofday(void) {
  mp_timeval tv;
  mp_gettimeofday(&tv);
  MP_END();
}

void p_sleep_usec(void) { /* her unsigned int */
  unsigned usec = nondet_uint();
  int r = mp_sleep_usec(usec);
  MP_CHECK(r == 0 || r == -1, "mp_sleep_usec 0/-1");
  MP_END();
}

void p_getenv_or_empty(void) {
  char *v = mp_getenv_or_empty("MINEPAINT_X");
  MP_CHECK(v != NULL, "getenv_or_empty NULL donmez");
  MP_END();
}

/* snprintf adaptorleri: her cap (int) ve tampon en az max(cap, 0) bayt; donus FmtLen = [r >= -1]. */
#define SNP_CASE(call)                                   \
  do {                                                  \
    int cap = nondet_int();                             \
    MP_ASSUME_TYPE(cap <= 64);                          \
    char *buf = malloc(cap > 0 ? (size_t)cap : 1);      \
    __CPROVER_assume(buf != NULL);                      \
    int r = call;                                       \
    MP_CHECK(r >= -1, "FmtLen: r >= -1");               \
    MP_CHECK(cap > 0 || r == -1, "cap <= 0 -> -1");     \
  } while (0)
void p_snprintf_adaptors(void) {
  SNP_CASE(mp_snprintf_d(buf, cap, "%f", nondet_double()));
  SNP_CASE(mp_snprintf_int(buf, cap, "%d", nondet_int()));
  SNP_CASE(mp_snprintf_ddd(buf, cap, "%f %f %f", 0.0, 1.0, 2.0));
  SNP_CASE(mp_snprintf_iddd(buf, cap, "%d %f %f %f", 1, 0.0, 1.0, 2.0));
  SNP_CASE(mp_snprintf_two_strings(buf, cap, "%s/%s", "a", "b"));
  MP_END();
}

void p_airlock_small(void) {
  int i = nondet_int(), n = nondet_int();
  MP_CHECK(airlock_int(i) == i, "airlock_int kimlik");
  MP_CHECK(airlock_below(i, n) == ((i >= 0 && n > 0 && i < n) ? 1 : 0), "airlock_below <-> 0 <= i < n");
  MP_CHECK(mp_ptr_is_null(NULL) == 1 && mp_ptr_is_null(&i) == 0, "mp_ptr_is_null");
  MP_END();
}

void p_airlock_word(void) { /* p NULL ya da en az n bayt (cagiranin sozlesmesi: xi2 maskesi mask_len bayt) */
  int i = nondet_int(), n = nondet_int();
  MP_ASSUME_TYPE(n <= 64);
  unsigned char *p = nondet_bool() ? NULL : malloc(n > 0 ? (size_t)n : 1);
  int v = airlock_word(p, i, n);
  MP_CHECK(v >= 0 && v <= 255, "airlock_word in [0, 255]");
  MP_CHECK(p != NULL || v == 0, "NULL -> 0");
  MP_END();
}

/* string = NUL ile biten C dizesi (ATS `string`); nesne boyu <= 8 (SINIR). Okuma nesne icinde; sonuc dize boyu. */
void p_airlock_cstr_len(void) {
  size_t sz = nondet_size_t();
  MP_ASSUME_TYPE(sz >= 1 && sz <= 8);
  char *s = malloc(sz);
  __CPROVER_assume(s != NULL);
  size_t z = nondet_size_t();
  MP_ASSUME_TYPE(z < sz && s[z] == 0); /* NUL ile biter */
  int r = airlock_cstr_len(nondet_bool() ? NULL : s);
  MP_CHECK(r >= 0 && r <= MP_AIRLOCK_CAP, "airlock_cstr_len in [0, CAP]");
  MP_CHECK(r == 0 || (size_t)r < sz, "nesne disina okumaz; NUL'a kadar");
  MP_END();
}
