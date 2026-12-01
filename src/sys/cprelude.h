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
#include <time.h>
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

static inline int mp_ptr_is_null(void *p) { return p == 0; }
/* Text(n) baytini 0..255 olarak okur; indeks sinirini (0 <= i < n) ATS tipi kanitlar (sys/buf.sats text_at). */
static inline int mp_text_byte(const void *s, int i) {
  const unsigned char *b = s;
  return b[i];
}
/* Text(n) muhru (sys/libc.dats text_seal): n >= 1 ATS tipindedir; s en az n baytlik bloktur. */
static inline void mp_text_store_last(char *s, int n) { s[n - 1] = 0; }
static inline int mp_fgets_ok(char *b, int n, FILE *f) { return fgets(b, n, f) != 0; }
/* G26 saat (CLOCK_IO, sys/libc.dats get_time_seconds): POSIX gettimeofday "shall return 0 and no value shall be reserved
   to indicate an error"; Linux yalniz gecersiz isaretcide (EFAULT) hata verir ve tv bu cagrinin yigin degiskenidir,
   tz NULL. Donus bilgi tasimaz: yalniz bu satirda atilir, ATS tipi void'dir. */
static inline void mp_gettimeofday(mp_timeval *tv) { gettimeofday(tv, NULL); }
/* Uyku (CLOCK_IO, sys/libc.dats sleep_usec): usleep >= 1 000 000 us icin EINVAL verebilir; nanosleep'te tv_nsec
   her zaman < 1e9 kurulur, yani tek hata yolu sinyalle erken uyanmadir (EINTR, -1). */
static inline int mp_sleep_usec(unsigned int usec) {
  struct timespec ts;
  ts.tv_sec = usec / 1000000u;
  ts.tv_nsec = (usec % 1000000u) * 1000u;
  return nanosleep(&ts, NULL);
}
/* ATS `string` C'de `char *`'dir (atstype_string); getenv de `char *` dondurur, bos dize sabiti C'de `char[1]`dir:
   donus tipi baglamanin gordugu tiple ayni, niteleyici dusuren donusum yok. ATS tarafi `string`'i degistirmez. */
static inline char *mp_getenv_or_empty(const char *name) {
  char *v = getenv(name);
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
   checked_int.cats ve memalloc.c'nin olumcul yollari (exit(70)) bunu kullanir. */
#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
#define MP_NORETURN _Noreturn
#else
#define MP_NORETURN __attribute__((noreturn))
#endif

/* G25: ATS_MEMALLOC_USER ayiricisi (tanimlar src/sys/memalloc.c; tek C birimi). Uretilen C bunlari
   pats_ccomp_memalloc_user.h uzerinden ATS_MALLOC/ATS_CALLOC/ATS_REALLOC/ATS_MFREE olarak cagirir; ATS
   tarafinda yalniz sys/libc.dats baglar (heap_new/heap_free, sayac okuyuculari). Hicbiri NULL dondurmez:
   hata `"event":"alloc_failed"` + exit(70). X11/GL/libc ic tahsisleri bu ayiricidan gecmez. */
void *atsruntime_malloc_user(size_t bsz);
void *atsruntime_calloc_user(size_t asz, size_t tsz);
void *atsruntime_realloc_user(void *ptr, size_t bsz);
void atsruntime_mfree_user(void *ptr);
void atsruntime_minit_user(void);
int mp_mem_live_blocks(void);
long mp_mem_live_bytes(void);
long mp_mem_alloc_calls_total(void);
void *mp_mem_first(void);
void *mp_mem_next(void *h);
long mp_mem_block_size(void *h);
long mp_mem_block_site(void *h);

#define MP_AIRLOCK_CAP 2000000

static inline int airlock_int(int i) { return i; }
/* airlock_below / airlock_word: yalniz C sinir okuyucularinin (x11/xi2_raw.cats) ic korumasidir;
   ATS tarafinda bildirimleri yoktur. */
static inline int airlock_below(int i, int n) {
  return (i >= 0 && n > 0 && i < n) ? 1 : 0;
}
static inline int airlock_word(const void *p, int i, int n) {
  const unsigned char *b = p;
  if (!b || !airlock_below(i, n)) return 0;
  return b[i];
}



static inline int airlock_cstr_len(const char *s) {
  if (!s) return 0;
  int n = 0;
  while (n < MP_AIRLOCK_CAP && s[n]) n++;
  return n;
}


/* C99 derleme zamani denetimi (memalloc.c ile ayni kalip; _Static_assert -std=gnu99 -pedantic altinda C11 uzantisi
   uyarisi verir): kosul yanlissa dizi boyu -1 olur ve derleme durur. Buf(k, 256) kapasiteleri. */
typedef char mp_xevbuf_cap_check[(sizeof(XEvent) <= 256) ? 1 : -1];
typedef char mp_swabuf_cap_check[(sizeof(XSetWindowAttributes) <= 256) ? 1 : -1];
typedef char mp_hintsbuf_cap_check[(sizeof(XSizeHints) <= 256) ? 1 : -1];

#include "x11/event.cats"
#include "x11/xi2_raw.cats"
#include "window/driver.cats"

#endif
