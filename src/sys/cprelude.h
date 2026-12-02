#ifndef MINEPAINT_CPRELUDE_H
#define MINEPAINT_CPRELUDE_H

/* Sistem baslik dosyalari ve _GNU_SOURCE / GL_GLEXT_PROTOTYPES burada DEGIL derleyici bayraklaridir: tek liste
   cmake/c_sysflags.txt (CMakeLists.txt, betikler, testler ve kapilar ayni dosyayi okur; bu dosyadan ONCE -include
   edilir). Bu baslik yalniz src/sys/memalloc.c'nin (src/ altinda kalan tek elle yazilmis C) ihtiyac duydugunu tasir:
   MP_NORETURN ve ayirici bildirimleri. Baska C yardimcisi, okuyucu ya da .cats yoktur. */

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

#endif
