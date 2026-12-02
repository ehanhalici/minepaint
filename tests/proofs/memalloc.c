/* tests/proofs/memalloc.c
   src/sys/memalloc.c sayan ayiricisi (kaynagin kendisi #include edilir). libc malloc/calloc/realloc/free CBMC'nin
   bellek modelidir ve --malloc-may-fail --malloc-fail-null ile her tahsis belirlenimsiz olarak NULL donebilir.
   exit() burada tanimlanir: yalniz 70 koduyla cagrilabilir (iddia), sonra yol biter.

   p_ops: bos ayiricidan baslayan, N_OPS uzunlugunda her islem dizisi (malloc/calloc/realloc/free ve _undef ikizleri,
   NULL serbest birakma, sayac/liste okuyuculari; boyutlar her size_t) K_SLOTS canli isaretci yuvasiyla. Her adimdan
   sonra: donen isaretci NULL degil ve istenen bayt kadar yazilabilir; calloc sifirlar; realloc eski icerigi korur;
   mp_mem_blocks/bytes canli yuvalarin sayisi/toplami; canli liste iki yonlu tutarli, sonlu, her dugum LIVE;
   mp_mem_live_blocks() == blok sayisi; tahsis cagrisi sayaci basarili tahsis basina tam 1 artar. NULL serbest
   birakma ve tahsis hatasi exit(70) ile biter (geri donmez). SINIR: N_OPS islem, K_SLOTS yuva.
   Alan disi (ispatlanmaz, C'de tanimsiz): serbest birakilmis ya da ayiricidan gelmeyen isaretciyi serbest birakmak
   (govde baslik okur: kullanimdan sonra erisim / yabanci bellek okuma). Bu yol yalniz tests/alloc ile sinanir.

   p_step_*: SINIRSIZ (tumevarimsal) adim: sayaclar tipteki her negatif olmayan degerde iken TEK bir islem sayaclari
   tasirmaz (mp_mem_link/unlink'in sayac aritmetigi, mp_mem_live_blocks doyurmasi). */
#include "proof.h"

void exit(int code) {
  MP_CHECK(code == 70, "exit yalniz 70 koduyla");
  __CPROVER_assume(0);
}

/* Cagiran adresi yalniz saklanan opak degerdir (MEMCHECK=2 dokumu); CBMC'de bu yerlesik yok: belirlenimsiz isaretci. */
void *nondet_voidp(void);
#define __builtin_return_address(n) nondet_voidp()
#include "sys/memalloc.c"

#define K_SLOTS 2
#define N_OPS 4

static void *slot[K_SLOTS];
static size_t ssz[K_SLOTS];
static int live[K_SLOTS];

static void check_state(void) {
  long nb = 0, by = 0;
  for (int i = 0; i < K_SLOTS; i++) {
    if (live[i]) {
      nb += 1;
      by += (long)ssz[i];
      MP_CHECK(slot[i] != NULL, "canli isaretci NULL degil");
      MP_CHECK(__CPROVER_w_ok(slot[i], ssz[i]), "canli blok istenen boyda yazilabilir");
    }
  }
  MP_CHECK(mp_mem_blocks == nb, "mp_mem_blocks == canli blok sayisi");
  MP_CHECK(mp_mem_bytes == by, "mp_mem_bytes == canli bayt toplami");
  MP_CHECK(mp_mem_live_blocks() == (int)nb, "mp_mem_live_blocks == blok sayisi");
  MP_CHECK(mp_mem_live_bytes() == by, "mp_mem_live_bytes == bayt toplami");
  mp_mem_hdr *h = mp_mem_first(), *prev = NULL;
  long n = 0;
  for (int s = 0; s <= K_SLOTS && h != NULL; s++) {
    MP_CHECK(h->magic == MP_MEM_MAGIC_LIVE, "listede yalniz LIVE dugum");
    MP_CHECK(h->prev == prev, "liste iki yonlu tutarli");
    int owned = 0;
    for (int i = 0; i < K_SLOTS; i++)
      if (live[i] && (mp_mem_hdr *)slot[i] - 1 == h) {
        owned = 1;
        MP_CHECK(mp_mem_block_size(h) == (long)ssz[i], "mp_mem_block_size == istenen boyut");
      }
    MP_CHECK(owned, "her liste dugumu bir canli yuvanin basligi");
    prev = h;
    h = mp_mem_next(h);
    n += 1;
  }
  MP_CHECK(h == NULL, "liste NULL ile biter (dongu yok)");
  MP_CHECK(n == nb, "liste uzunlugu == blok sayisi");
}

static unsigned char mark(void *p, size_t n) {
  unsigned char v = nondet_uchar();
  if (n > 0) ((unsigned char *)p)[n - 1] = v, ((unsigned char *)p)[0] = v;
  return v;
}

void p_ops(void) {
  for (int step = 0; step < N_OPS; step++) {
    unsigned op = nondet_uint(), k = nondet_uint();
    __CPROVER_assume(k < K_SLOTS);
    long calls0 = mp_mem_alloc_calls_total();
    if (op == 0 || op == 1) { /* malloc / malloc_undef */
      if (live[k]) continue;
      size_t n = nondet_size_t();
      void *p = op == 0 ? atsruntime_malloc_user(n) : atsruntime_malloc_undef(n);
      MP_CHECK(p != NULL, "malloc NULL dondurmez");
      MP_CHECK(mp_mem_alloc_calls_total() == calls0 + 1, "tahsis sayaci +1");
      slot[k] = p, ssz[k] = n, live[k] = 1;
    } else if (op == 2 || op == 3) { /* calloc / calloc_undef */
      if (live[k]) continue;
      size_t a = nondet_size_t(), b = nondet_size_t();
      void *p = op == 2 ? atsruntime_calloc_user(a, b) : atsruntime_calloc_undef(a, b);
      size_t n = a * b; /* geri dondu: tasma yok (yoksa exit(70)) */
      MP_CHECK(p != NULL, "calloc NULL dondurmez");
      MP_CHECK(n == 0 || (((unsigned char *)p)[0] == 0 && ((unsigned char *)p)[n - 1] == 0), "calloc sifirlar");
      MP_CHECK(mp_mem_alloc_calls_total() == calls0 + 1, "tahsis sayaci +1");
      slot[k] = p, ssz[k] = n, live[k] = 1;
    } else if (op == 4 || op == 5) { /* realloc / realloc_undef (canli ya da NULL isaretci) */
      size_t n = nondet_size_t();
      void *old = live[k] ? slot[k] : NULL;
      size_t on = live[k] ? ssz[k] : 0;
      unsigned char v = live[k] ? mark(old, on) : 0;
      void *p = op == 4 ? atsruntime_realloc_user(old, n) : atsruntime_realloc_undef(old, n);
      MP_CHECK(p != NULL, "realloc NULL dondurmez");
      MP_CHECK(on == 0 || n == 0 || ((unsigned char *)p)[0] == v, "realloc icerigi korur");
      MP_CHECK(mp_mem_alloc_calls_total() == calls0 + 1, "tahsis sayaci +1");
      slot[k] = p, ssz[k] = n, live[k] = 1;
    } else if (op == 6 || op == 7) { /* free / free_undef (canli isaretci) */
      if (!live[k]) continue;
      if (op == 6) atsruntime_mfree_user(slot[k]); else atsruntime_mfree_undef(slot[k]);
      MP_CHECK(mp_mem_alloc_calls_total() == calls0, "serbest birakma sayaci degistirmez");
      live[k] = 0;
    } else if (op == 8) { /* NULL serbest birakma: exit(70), geri donmez */
      atsruntime_mfree_user(NULL);
      MP_CHECK(0, "free(NULL) geri donmemeli");
    } else {
      continue;
    }
    check_state();
  }
  for (int i = 0; i < K_SLOTS; i++)
    if (live[i]) atsruntime_mfree_user(slot[i]);
  MP_CHECK(mp_mem_blocks == 0 && mp_mem_bytes == 0 && mp_mem_first() == NULL, "hepsi birakilinca sayaclar 0, liste bos");
  MP_END();
}

/* Tumevarimsal sayac adimlari: sayaclar her negatif olmayan degerde (onceki gecmis ne olursa olsun). */
static void any_counters(void) {
  mp_mem_blocks = nondet_long();
  mp_mem_bytes = nondet_long();
  mp_mem_alloc_calls = nondet_long();
  MP_ASSUME_TYPE(mp_mem_blocks >= 0 && mp_mem_bytes >= 0 && mp_mem_alloc_calls >= 0);
}

void p_step_alloc(void) {
  any_counters();
  long b0 = mp_mem_blocks, y0 = mp_mem_bytes;
  size_t n = nondet_size_t();
  void *p = atsruntime_malloc_user(n);
  MP_CHECK(p != NULL, "malloc NULL dondurmez");
  MP_CHECK(mp_mem_blocks == b0 + 1 && mp_mem_bytes == y0 + (long)n, "sayaclar tam artar (tasmadan)");
  MP_CHECK(mp_mem_alloc_calls >= 0, "cagri sayaci negatif olmaz");
  MP_CHECK(mp_mem_live_blocks() >= 0, "mp_mem_live_blocks >= 0 (doyurma)");
  MP_END();
}

void p_step_realloc(void) {
  void *p = atsruntime_malloc_user(nondet_size_t());
  any_counters();
  MP_ASSUME_TYPE(mp_mem_blocks >= 1 && mp_mem_bytes >= (long)((mp_mem_hdr *)p - 1)->size); /* p canli */
  long b0 = mp_mem_blocks;
  size_t n = nondet_size_t();
  void *q = atsruntime_realloc_user(p, n);
  MP_CHECK(q != NULL, "realloc NULL dondurmez");
  MP_CHECK(mp_mem_blocks == b0, "realloc blok sayisini korur");
  MP_CHECK(mp_mem_alloc_calls >= 0 && mp_mem_bytes >= 0, "sayaclar negatif olmaz");
  MP_END();
}

void p_step_free(void) {
  void *p = atsruntime_malloc_user(nondet_size_t());
  any_counters();
  long b0 = mp_mem_blocks;
  atsruntime_mfree_user(p); /* sayac alt tasmasi exit(70) */
  MP_CHECK(mp_mem_blocks == b0 - 1 && mp_mem_blocks >= 0 && mp_mem_bytes >= 0, "free sayaclari tam azaltir, negatif olmaz");
  MP_END();
}

/* mp_mem_block_site: (uintptr_t fark) -> long donusumu C11 6.3.1.3p3'e gore uygulama tanimlidir (UB degil; clang/gcc
   2^64 modulo); bu yuzden bu ispatta --conversion-check yoktur (manifest). Okuma: canli blogun basligi. */
void p_block_site(void) {
  void *p = atsruntime_malloc_user(nondet_size_t());
  (void)mp_mem_block_site((mp_mem_hdr *)p - 1);
  MP_CHECK(mp_mem_block_site(NULL) == 0, "NULL -> 0");
  MP_END();
}

void p_live_blocks_sat(void) {
  any_counters();
  int r = mp_mem_live_blocks();
  MP_CHECK(r >= 0 && (mp_mem_blocks > INT_MAX ? r == INT_MAX : r == mp_mem_blocks), "mp_mem_live_blocks doyurmali int");
  MP_END();
}
