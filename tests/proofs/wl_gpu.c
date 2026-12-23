/* tests/proofs/wl_gpu.c: ekran karti bicim tablosu (win_wl/gpu_pure.dats) ve yuzeyin sayilari (surf_gl_wl/gpu_line_pure.dats), patsopt'un
   URETTIGI C uzerinde. Tablo ispatlarinda baytlar ve numaralar keyfidir; satir sayisi kucuktur (genel boy, sinir ve sonlanma tipte). */
#include "proof.h"
#ifdef TABLE
#include "win_wl_gpu_pure_dats.c"
typedef R_win_wl_gpu_pure__ix__use Ent;
#define XRGB 0x34325258u
#define IN_CAP 65536
#define MOD_N 64
static unsigned char b[16 * ROWS + 16]; /* tipte IN_CAP; ispatin okuyabilecegi kadari */
static Ent t[MOD_N], t0[MOD_N];
/* wl.word: little-endian okuma. */
static int limit;
atstkind_t0ype(atstype_uint) wl_wire_word(atsrefarg0_type(atstkind_type(atstype_ptrk)) p, atstkind_t0ype(atstype_int) i) {
  MP_CHECK(p == (void *)b && i >= 0 && i + 4 <= limit, "okuma tablonun icinde");
  return (uint32_t)b[i] | (uint32_t)b[i + 1] << 8 | (uint32_t)b[i + 2] << 16 | (uint32_t)b[i + 3] << 24;
}

void p_wl_gpu_scan(void) {
  int n = nondet_int(), c = 0;
  MP_ASSUME_TYPE(0 <= n && n <= IN_CAP);
  __CPROVER_assume(n <= 16 * ROWS + 15);
  __CPROVER_havoc_object(b);
  limit = n;
  int k = wl_gpu_scan(b, n, t);
  for (int i = 0; i < n / 16; i++) {
    if (wl_wire_word(b, 16 * i) != XRGB) continue;
    MP_CHECK(t[c].atslab__ix == i && t[c].atslab__lo == wl_wire_word(b, 16 * i + 8) && t[c].atslab__hi == wl_wire_word(b, 16 * i + 12) && !t[c].atslab__use,
             "satir sirasiyla, duzeniyle ve henuz kabul edilmemis tutulur");
    c++;
  }
  MP_CHECK(k == c, "XRGB8888 satirlarinin hepsi, yalniz onlar; yarim satir okunmaz");
  MP_END();
}

void p_wl_gpu_mark(void) {
  int at = nondet_int(), len = nondet_int(), c = nondet_int();
  MP_ASSUME_TYPE(0 <= at && at <= IN_CAP && 0 <= len && len <= IN_CAP && at + len <= IN_CAP && 0 <= c && c <= MOD_N);
  __CPROVER_assume(at <= 8 && len <= 7 && c <= ROWS);
  __CPROVER_havoc_object(b);
  for (int i = 0; i < ROWS + 1; i++) {
    Ent e;
    MP_ASSUME_TYPE(e.atslab__ix >= 0 && e.atslab__ix <= 65535);
    e.atslab__use = nondet_bool();
    if (i > 0) __CPROVER_assume(e.atslab__ix > t[i - 1].atslab__ix); /* gpu_scan: satirlar artan sirada */
    t[i] = t0[i] = e;
  }
  wl_gpu_mark(b, at, len, t, c);
  for (int i = 0; i < ROWS + 1; i++) {
    _Bool hit = 0;
    for (int j = 0; j < len / 2; j++) hit |= (b[at + 2 * j] | b[at + 2 * j + 1] << 8) == t0[i].atslab__ix;
    MP_CHECK((t[i].atslab__use != 0) == (t0[i].atslab__use != 0 || (i < c && hit)), "kabul edilen = adi gecen satirlar; onceki kademeninki kalir");
    MP_CHECK(t[i].atslab__ix == t0[i].atslab__ix && t[i].atslab__hi == t0[i].atslab__hi && t[i].atslab__lo == t0[i].atslab__lo, "satirin kendisi degismez");
  }
  MP_END();
}
#else
#include "surf_gl_wl_gpu_line_pure_dats.c"
/* gpu_pure.dats mod_implicit. */
atstkind_t0ype(atstype_bool) wl_mod_implicit(atstkind_t0ype(atstype_uint) hi, atstkind_t0ype(atstype_uint) lo) { return hi == 0xffffffu && lo == 0xffffffffu; }

/* dev_t: Linux kodlamasi (sysmacros.h gnu_dev_major / gnu_dev_minor), butun 2^64 deger. */
void p_wl_dev(void) {
  uint64_t d = nondet_ulong();
  uint32_t hi = (uint32_t)(d >> 32), lo = (uint32_t)(d & 0xffffffffu);
  uint32_t major = (uint32_t)((d >> 8) & 0xfff) | (uint32_t)((d >> 32) & 0xfffff000u);
  uint32_t minor = (uint32_t)(d & 0xff) | (uint32_t)((d >> 12) & 0xffffff00u);
  MP_CHECK(wl_dev_major(hi, lo) == major, "major");
  MP_CHECK(wl_dev_minor(hi, lo) == minor, "minor");
  uint32_t w = nondet_uint();
  MP_CHECK(wl_word_double(w) == (double)w && wl_word_double(w) >= 0 && (uint32_t)wl_word_double(w) == w, "yola yazilan sayi tam degerdir");
  MP_END();
}

/* 64 bitlik duzen <-> iki sozcuk: butun degerler, iki yonde ozdeslik. */
void p_wl_mod_words(void) {
  uint64_t m = nondet_ulong();
  uint32_t hi = nondet_uint(), lo = nondet_uint();
  int c = nondet_int();
  MP_ASSUME_TYPE(0 <= c && c <= 64);
  MP_CHECK(wl_mod_high(m) == (uint32_t)(m >> 32) && wl_mod_low(m) == (uint32_t)(m & 0xffffffffu), "sozcukler");
  MP_CHECK(wl_mod_join(hi, lo) == ((uint64_t)hi << 32 | lo), "birlestirme");
  __typeof__(wl_mod_said(c, m)) s = wl_mod_said(c, m);
  uint64_t said = (uint64_t)s.atslab__hi << 32 | s.atslab__lo;
  MP_CHECK(said == (c > 0 ? m : 0x00ffffffffffffffull), "listeden secilen duzen aynen, yoksa DRM_FORMAT_MOD_INVALID");
  MP_END();
}

/* Kucuk kararlar: butun degerler. */
void p_wl_gpu_fates(void) {
  R_surf_gl_wl_gpu_line_pure__ix__use e;
  int planes = nondet_int(), n = nondet_int(), k = nondet_int(), a = nondet_int(), z = nondet_int();
  e.atslab__use = nondet_bool();
  _Bool inv = e.atslab__hi == 0xffffffu && e.atslab__lo == 0xffffffffu;
  MP_CHECK((wl_mod_fits(e, planes) != 0) == (e.atslab__use && planes == 1 && !inv), "listeye yalniz kabul edilen, tek duzlemli, acik duzen girer");
  MP_CHECK((wl_mod_vague(e) != 0) == (e.atslab__use && inv), "surucuye birakma yalniz bilesimci acikca kabul ettiyse");
  MP_ASSUME_TYPE(0 <= n);
  int c = wl_count_in(k, n);
  MP_CHECK(c >= 0 && c <= n && (k < 0 || k > n || c == k), "bicim sayisi dizinin icinde");
  MP_ASSUME_TYPE(0 <= a && a < 3 && 0 <= z && z < 3);
  MP_CHECK(wl_layout_of(n <= 64 ? n : 64, TAG(a)) == (n > 0 ? TAG(0) : TAG(a)), "liste doluysa liste, degilse oteki karar");
  MP_CHECK((wl_fit_news(TAG(a), TAG(z)) != 0) == (z == 2 && a != 2), "boyut arizasi yalniz basladiginda yazilir");
  MP_CHECK((wl_frame_news(TAG(a), TAG(z)) != 0) == (z == 2 && a != 2), "kare arizasi yalniz basladiginda yazilir");
  MP_CHECK(wl_frame_after(TAG(a), TAG(z)) == (z == 1 ? TAG(a) : TAG(z)), "atlanan kare durumu degistirmez");
  MP_END();
}
#endif
