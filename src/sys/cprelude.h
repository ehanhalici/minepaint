#ifndef MINEPAINT_CPRELUDE_H
#define MINEPAINT_CPRELUDE_H

/* Sistem baslik dosyalari ve _GNU_SOURCE / GL_GLEXT_PROTOTYPES burada DEGIL derleyici bayraklaridir: tek liste
   cmake/c_sysflags.txt (CMakeLists.txt, betikler, testler ve kapilar ayni dosyayi okur; bu dosyadan ONCE -include
   edilir). Bu baslik yalniz henuz ATS'e tasinmamis yardimcilari tasir. */

/* Text(n) baytini 0..255 olarak okur; indeks sinirini (0 <= i < n) ATS tipi kanitlar (sys/buf.sats text_at). */
static inline int mp_text_byte(const void *s, int i) {
  const unsigned char *b = s;
  return b[i];
}
/* Text(n) muhru (sys/libc.dats text_seal): n >= 1 ATS tipindedir; s en az n baytlik bloktur. */
static inline void mp_text_store_last(char *s, int n) { s[n - 1] = 0; }
static inline int mp_fgets_ok(char *b, int n, FILE *f) { return fgets(b, n, f) != 0; }
/* Donmeyen fonksiyon isareti: C11 _Noreturn, C99 (-std=gnu99 -pedantic) altinda GNU ozniteligi.
   memalloc.c'nin olumcul yollari (exit(70)) bunu kullanir. */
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

/* C99 derleme zamani denetimi (memalloc.c ile ayni kalip; _Static_assert -std=gnu99 -pedantic altinda C11 uzantisi
   uyarisi verir): kosul yanlissa dizi boyu -1 olur ve derleme durur. Buf(k, 256) kapasiteleri. */
typedef char mp_xevbuf_cap_check[(sizeof(XEvent) <= 256) ? 1 : -1];
typedef char mp_swabuf_cap_check[(sizeof(XSetWindowAttributes) <= 256) ? 1 : -1];
typedef char mp_hintsbuf_cap_check[(sizeof(XSizeHints) <= 256) ? 1 : -1];

#include "x11/event.cats"
#include "x11/xi2_raw.cats"

#endif
