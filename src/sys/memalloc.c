/* src/sys/memalloc.c
   G25 ayirici tutarliligi: ATS_MEMALLOC_USER kipinin tek ayiricisi. Uretilen her C birimi
   ATS_MALLOC/ATS_CALLOC/ATS_REALLOC/ATS_MFREE'yi (pats_ccomp_memalloc.h) atsruntime_*_user adlarina
   esler; datavtype kuruculari, arrayref/arrayptr_make*, kapanislar, Some_vt, prelude dizeleri ve
   sys/libc.dats heap_new/heap_free hep buradan gecer. Bu dosya tek bir C birimi olarak derlenir (CMake
   add_executable; tests/alloc/run.sh); bildirimler src/sys/cprelude.h'tadir.

   Sayan ayirici libc uzerindedir: her blogun onunde 48 baytlik bir baslik (boyut, sihirli sayi, cagiran
   adresi, canli liste baglari) durur; canli blok ve canli bayt sayaclari tutulur.
   - Tahsis hatasi (libc NULL, boyut tasmasi) cagirana NULL olarak donmez:
     {"level":"fatal","event":"alloc_failed",...} + exit(70).
   - NULL serbest birakma, sihirli sayisi tutmayan blok (cift serbest birakma / yabanci isaretci) ve sayac
     alt tasmasi: {"level":"fatal","event":"free_invalid",...} + exit(70).
   - Canli liste yalniz MINEPAINT_MEMCHECK=2 dokumu icindir (sys/libc.dats mem_live_report); dongu ATS
     tarafindadir (R16: C'de algoritma yok).
   Sinir: X11 (XOpenDisplay, XGetVisualInfo, XFree ...), GL/GLX ve libc'nin kendi tahsisleri (fopen,
   getenv ...) bu ayiricidan GECMEZ ve sayaclara girmez. Tek is parcacigi varsayilir (uygulama kendi is
   parcacigini acmaz; Mesa'nin is parcaciklari bu ayiriciyi cagirmaz). Sayac bir sinamadir, ispat degildir. */
#include <limits.h>
#include <stddef.h>
#include <stdint.h>

/* Baslik 16'nin kati olmali ki kullaniciya verilen adres malloc ile ayni hizada kalsin. */
typedef struct mp_mem_hdr {
  size_t size;
  size_t magic;
  void *site;
  struct mp_mem_hdr *prev;
  struct mp_mem_hdr *next;
  size_t pad;
} mp_mem_hdr;

/* C99 derleme zamani denetimi (_Static_assert -pedantic altinda C11 uzantisi uyarisi verir). */
typedef char mp_mem_hdr_align_check[(sizeof(mp_mem_hdr) % 16 == 0) ? 1 : -1];

#define MP_MEM_MAGIC_LIVE ((size_t)0x4d504c4956454d31ULL) /* "MPLIVEM1" */
#define MP_MEM_MAGIC_DEAD ((size_t)0x4d50444541444d31ULL) /* "MPDEADM1" */

static long mp_mem_blocks;
static long mp_mem_bytes;
static mp_mem_hdr *mp_mem_head;
/* Basarili tahsis cagrisi sayaci (malloc/calloc/realloc; azalmaz): MINEPAINT_MEMCHECK=3 olay dongusunun basinda ve
   sonunda yazar (sys/mem_io.sats mem_alloc_mark), duman testi dongu icinde tahsis olmadigini sinar. */
static long mp_mem_alloc_calls;

MP_NORETURN static void mp_mem_alloc_failed(const char *op, size_t a, size_t b) {
  fprintf(stderr,
          "{\"level\":\"fatal\",\"event\":\"alloc_failed\",\"status\":\"failed\",\"op\":\"%s\",\"a\":%zu,\"b\":%zu}\n",
          op, a, b);
  exit(70);
}

MP_NORETURN static void mp_mem_free_invalid(const char *reason, void *p) {
  fprintf(stderr,
          "{\"level\":\"fatal\",\"event\":\"free_invalid\",\"status\":\"failed\",\"reason\":\"%s\",\"ptr\":\"%p\"}\n",
          reason, p);
  exit(70);
}

#ifdef MINEPAINT_MEMALLOC_TEST_HOOKS
/* Yalniz tests/alloc derlemesinde: MINEPAINT_ALLOC_FAIL_AT=k ise k'inci tahsis (1 tabanli) libc NULL'u
   gibi davranir. Uygulama derlemesinde bu kanca yoktur. */
static long mp_mem_alloc_count;
static int mp_mem_forced_failure(void) {
  const char *v = getenv("MINEPAINT_ALLOC_FAIL_AT");
  mp_mem_alloc_count += 1;
  return v != NULL && atol(v) == mp_mem_alloc_count;
}
#else
static int mp_mem_forced_failure(void) { return 0; }
#endif

static void mp_mem_link(mp_mem_hdr *h, size_t size, void *site) {
  h->size = size;
  h->magic = MP_MEM_MAGIC_LIVE;
  h->site = site;
  h->prev = NULL;
  h->next = mp_mem_head;
  h->pad = 0;
  if (mp_mem_head != NULL) mp_mem_head->prev = h;
  mp_mem_head = h;
  mp_mem_blocks += 1;
  mp_mem_bytes += (long)size;
}

static mp_mem_hdr *mp_mem_unlink(void *p, const char *op) {
  mp_mem_hdr *h;
  if (p == NULL) mp_mem_free_invalid(op, p);
  h = (mp_mem_hdr *)p - 1;
  if (h->magic != MP_MEM_MAGIC_LIVE) mp_mem_free_invalid("bad_magic", p);
  if (mp_mem_blocks <= 0 || mp_mem_bytes < (long)h->size) mp_mem_free_invalid("counter_underflow", p);
  if (h->prev != NULL) h->prev->next = h->next;
  else mp_mem_head = h->next;
  if (h->next != NULL) h->next->prev = h->prev;
  h->magic = MP_MEM_MAGIC_DEAD;
  mp_mem_blocks -= 1;
  mp_mem_bytes -= (long)h->size;
  return h;
}

static void *mp_mem_alloc_site(size_t bsz, int zero, void *site, const char *op) {
  mp_mem_hdr *h;
  size_t tot;
  if (__builtin_add_overflow(bsz, sizeof(mp_mem_hdr), &tot) || bsz > (size_t)LONG_MAX)
    mp_mem_alloc_failed(op, bsz, 0);
  h = mp_mem_forced_failure() ? NULL : (zero ? calloc(1, tot) : malloc(tot));
  if (h == NULL) mp_mem_alloc_failed(op, bsz, 0);
  mp_mem_link(h, bsz, site);
  mp_mem_alloc_calls += 1;
  return h + 1;
}

void *atsruntime_malloc_user(size_t bsz) {
  return mp_mem_alloc_site(bsz, 0, __builtin_return_address(0), "malloc");
}

void *atsruntime_calloc_user(size_t asz, size_t tsz) {
  size_t bsz;
  if (__builtin_mul_overflow(asz, tsz, &bsz)) mp_mem_alloc_failed("calloc", asz, tsz);
  return mp_mem_alloc_site(bsz, 1, __builtin_return_address(0), "calloc");
}

void atsruntime_mfree_user(void *ptr) { free(mp_mem_unlink(ptr, "free_null")); }

/* realloc(NULL, n) = malloc(n); realloc(p, 0) bos bir blok dondurur (NULL degil). Eski blok listeden
   cikarilir, libc realloc'tan sonra yeni adresle yeniden baglanir; basarisizlikta surec durur. */
void *atsruntime_realloc_user(void *ptr, size_t bsz) {
  void *site = __builtin_return_address(0);
  mp_mem_hdr *h;
  mp_mem_hdr *n;
  size_t tot;
  if (ptr == NULL) return mp_mem_alloc_site(bsz, 0, site, "realloc");
  if (__builtin_add_overflow(bsz, sizeof(mp_mem_hdr), &tot) || bsz > (size_t)LONG_MAX)
    mp_mem_alloc_failed("realloc", bsz, 0);
  h = mp_mem_unlink(ptr, "realloc_null");
  n = mp_mem_forced_failure() ? NULL : realloc(h, tot);
  if (n == NULL) mp_mem_alloc_failed("realloc", bsz, 0);
  mp_mem_link(n, bsz, site);
  mp_mem_alloc_calls += 1;
  return n + 1;
}

/* ATS_MINIT (atspre_minit_gc): libc uzerinde hazirlik gerekmez. */
void atsruntime_minit_user(void) {}

/* _undef adlari: pats_ccomp_runtime_memalloc.c bunlari yalniz LIBC/GCBDW kipinde tanimlar; USER kipinde
   ayni ayiriciya yonlendirilir ki bayraksiz derlenmis bir birim de ayni sayaclara dussun. */
void atsruntime_mfree_undef(void *ptr) { atsruntime_mfree_user(ptr); }
void *atsruntime_malloc_undef(size_t bsz) {
  return mp_mem_alloc_site(bsz, 0, __builtin_return_address(0), "malloc");
}
void *atsruntime_calloc_undef(size_t asz, size_t tsz) { return atsruntime_calloc_user(asz, tsz); }
void *atsruntime_realloc_undef(void *ptr, size_t bsz) { return atsruntime_realloc_user(ptr, bsz); }

/* --- Sayac ve canli liste okuyuculari (ATS yuzu: sys/mem_io.sats; sarmalayicilar sys/libc.dats) ---
   Donusler negatif olmaz: sayaclar yalniz mp_mem_link/unlink'te degisir ve alt tasma durdurulur. */
int mp_mem_live_blocks(void) { return mp_mem_blocks > INT_MAX ? INT_MAX : (int)mp_mem_blocks; }
long mp_mem_live_bytes(void) { return mp_mem_bytes; }
long mp_mem_alloc_calls_total(void) { return mp_mem_alloc_calls; }
void *mp_mem_first(void) { return mp_mem_head; }
void *mp_mem_next(void *h) { return h == NULL ? NULL : ((mp_mem_hdr *)h)->next; }
long mp_mem_block_size(void *h) { return h == NULL ? 0 : (long)((mp_mem_hdr *)h)->size; }
/* Tahsis yeri, yurutulebilirin yukleme adresine gore ofset (PIE): `addr2line -f -e minepaint 0x<ofset>`.
   __executable_start GNU ld ve lld tarafindan tanimlanir. */
extern char __executable_start;
long mp_mem_block_site(void *h) {
  if (h == NULL) return 0;
  return (long)((uintptr_t)((mp_mem_hdr *)h)->site - (uintptr_t)&__executable_start);
}
