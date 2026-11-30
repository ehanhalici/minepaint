#ifndef MINEPAINT_CPRELUDE_H
#define MINEPAINT_CPRELUDE_H

#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <unistd.h>
#include <sys/time.h>
#include <sys/stat.h>
#ifndef GL_GLEXT_PROTOTYPES
#define GL_GLEXT_PROTOTYPES
#endif
#include <GL/gl.h>
#include <GL/glext.h>
#include <GL/glx.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/keysym.h>
#include <X11/cursorfont.h>

typedef struct timeval mp_timeval;

static inline float mp_uint_to_float(unsigned int x) { return (float)x; }
static inline unsigned int mp_float_to_uint(float x) { return (unsigned int)x; }
static inline void *mp_id_ptr(void *p) { return p; }
static inline long mp_ulint_to_lint(unsigned long x) { return (long)x; }
static inline void *mp_null_ptr(void) { return 0; }
static inline int mp_ptr_is_null(void *p) { return p == 0; }
static inline int mp_text_byte(const char *s, int i) { return (unsigned char)s[i]; }
static inline void mp_text_store0(char *s, int i) { s[i] = 0; }
static inline int mp_fgets_ok(char *b, int n, FILE *f) { return fgets(b, n, f) != 0; }
static inline const char *mp_getenv_or_empty(const char *name) {
  const char *v = getenv(name);
  return v ? v : "";
}
/* snprintf sinir adaptorleri (G18): ATS kapasiteyi `int(n)` (n > 0, tampon boyu) olarak verir; int -> size_t
   donusumu yalniz burada ve pozitiflik denetiminden sonra yapilir. Donus ATS tipi [r:int | r >= ~1]'e uyar:
   >= 0 yazilmak istenen bayt sayisi (>= cap ise cikti kesildi), -1 kapasite reddi ya da bicimleme hatasi. */
static inline int mp_snprintf_ret(int r) { return r < 0 ? -1 : r; }
static inline int mp_snprintf_d(char *buf, int cap, const char *fmt, double v) {
  if (cap <= 0) return -1;
  return mp_snprintf_ret(snprintf(buf, (size_t)cap, fmt, v));
}
static inline int mp_snprintf_int(char *buf, int cap, const char *fmt, int v) {
  if (cap <= 0) return -1;
  return mp_snprintf_ret(snprintf(buf, (size_t)cap, fmt, v));
}
static inline int mp_snprintf_ddd(char *buf, int cap, const char *fmt, double x, double y,
                                  double z) {
  if (cap <= 0) return -1;
  return mp_snprintf_ret(snprintf(buf, (size_t)cap, fmt, x, y, z));
}
static inline int mp_snprintf_iddd(char *buf, int cap, const char *fmt, int i, double x,
                                   double y, double z) {
  if (cap <= 0) return -1;
  return mp_snprintf_ret(snprintf(buf, (size_t)cap, fmt, i, x, y, z));
}
static inline int mp_snprintf_two_strings(char *buf, int cap, const char *fmt,
                                          const char *s1, const char *s2) {
  if (cap <= 0) return -1;
  return mp_snprintf_ret(snprintf(buf, (size_t)cap, fmt, s1, s2));
}

/* Donmeyen fonksiyon isareti: C11 _Noreturn, C99 (-std=gnu99 -pedantic) altinda GNU ozniteligi.
   anth_die_box / anth_die_flat / anth_die_drop'un ATS tipindeki "deger uretir" iddiasi buna dayanir. */
#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
#define MP_NORETURN _Noreturn
#else
#define MP_NORETURN __attribute__((noreturn))
#endif

/* Deterministic abort: one structured line on stderr, then exit(70). Never returns. */
static inline const char *anth_event_name(int code) {
  switch (code) {
  case 1: return "alloc_failed";
  case 2: return "contract_violation";
  default: return code >= 10 && code <= 18 ? "recursion_fuel" : "unknown";
  }
}
static inline const char *anth_site_name(int code) {
  switch (code) {
  case 15: return "dab_loop";
  default: return "";
  }
}
MP_NORETURN static inline void anth_die_c(int code) {
  fprintf(stderr, "{\"level\":\"fatal\",\"event\":\"%s\",\"site\":\"%s\"}\n",
          anth_event_name(code), anth_site_name(code));
  exit(70);
}
MP_NORETURN static inline void anth_die_void_c(int code) { anth_die_c(code); }
MP_NORETURN static inline int anth_die_int_c(int code) { anth_die_c(code); }
MP_NORETURN static inline double anth_die_dbl_c(int code) { anth_die_c(code); }
MP_NORETURN static inline void *anth_die_box_c(int code) { anth_die_c(code); }
/* Tipli olum (anth_die_flat / anth_die_drop): `out` ATS'te `&a? >> a` / `&a >> a?` referansidir;
   hicbir zaman yazilmaz cunku fonksiyon donmez. */
MP_NORETURN static inline void anth_die_into(int code, void *out) { (void)out; anth_die_c(code); }

#define MP_AIRLOCK_CAP 2000000

/* airlock_nat: negatif deger sozlesme ihlalidir; sessiz kirpma yok, yapilandirilmis satir + exit(70). */
MP_NORETURN static inline void anth_airlock_nat_fail(int i) {
  fprintf(stderr, "{\"level\":\"fatal\",\"event\":\"airlock_nat\",\"status\":\"failed\",\"value\":%d}\n", i);
  exit(70);
}
static inline int airlock_nat(int i) {
  if (i < 0) anth_airlock_nat_fail(i);
  return i;
}
static inline int airlock_int(int i) { return i; }
/* airlock_below / airlock_word: yalniz C sinir okuyucularinin (x11/xi2_raw.cats) ic korumasidir;
   ATS tarafinda bildirimleri yoktur. */
static inline int airlock_below(int i, int n) {
  return (i >= 0 && n > 0 && i < n) ? 1 : 0;
}
static inline int airlock_word(const void *p, int i, int n) {
  if (!p || !airlock_below(i, n)) return 0;
  return (int)((const unsigned char *)p)[i];
}



static inline int airlock_cstr_len(const char *s) {
  if (!s) return 0;
  int n = 0;
  while (n < MP_AIRLOCK_CAP && s[n]) n++;
  return n;
}


_Static_assert(sizeof(XEvent) <= 256, "XEvBuf kapasitesi yetersiz");
_Static_assert(sizeof(XSetWindowAttributes) <= 256, "SwaBuf kapasitesi yetersiz");
_Static_assert(sizeof(XSizeHints) <= 256, "HintsBuf kapasitesi yetersiz");

#include "x11/event.cats"
#include "x11/xi2_raw.cats"

#endif
