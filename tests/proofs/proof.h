/* tests/proofs/proof.h
   Ortak ispat basligi: uygulamanin derlemesiyle ayni sistem bayraklari (cmake/c_sysflags.txt; run.sh verir), uretilen
   ad makrolari (mp_names.h) ve
   FLit tablosu (flit_table.h; ikisi de run.sh/gen_names.py ciktisi). Girdiler CBMC'nin belirlenimsiz degerleridir
   (`nondet_*` govdesiz islevler): her bit deseni (NaN, +-inf, alt normal, +-0 dahil). Bir kisit yalniz ATS tipinin
   degismeziyse `MP_ASSUME_TYPE` ile yazilir (ispatin varsaydigi tam olarak budur). */
#ifndef MP_PROOF_H
#define MP_PROOF_H

#include "mp_sys.h" /* cmake/c_sysflags.txt `-include` ciftleri (run.sh uretir) */
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <limits.h>
#include "mp_names.h"
#include "flit_table.h"

float nondet_float(void);
double nondet_double(void);
int nondet_int(void);
unsigned int nondet_uint(void);
long nondet_long(void);
unsigned long nondet_ulong(void);
size_t nondet_size_t(void);
unsigned char nondet_uchar(void);
_Bool nondet_bool(void);

/* ATS tipinin degismezi (tek kaynak: ilgili .sats); baska varsayim yok. */
#define MP_ASSUME_TYPE(c) __CPROVER_assume(c)
/* Dis dunya sozlesmesi (X sunucusu, libc): tipte olmayan, guvenilen tek satir. */
#define MP_ASSUME_EXTERNAL(c) __CPROVER_assume(c)
/* Bosluk (vacuity) denetimi: run.sh her ispati bir kez de -DMP_VACUITY ile kosar; o kosuda bu satir BASARISIZ olmali
   (varsayimlar altinda govdenin sonu erisilebilir). Varsayimlar celisseydi ispat bos yere gecerdi. */
#ifdef MP_VACUITY
#define MP_END() __CPROVER_assert(0, "vacuity: end reachable")
#define MP_CHECK(c, msg) ((void)0)
#else
#define MP_END() ((void)0)
#define MP_CHECK(c, msg) __CPROVER_assert((c), msg)
#endif

/* FLit datatype'inin C temsili: veri tasimayan kurucu, etiketi isaretci degeri olan kutudur (pats_ccomp_instrset.h
   ATSCKpat_con0: `pmv == (void*)tag`). */
#define TAG(i) ((void *)(size_t)(i))

static inline float bits_f(uint32_t u) { float f; memcpy(&f, &u, sizeof f); return f; }
static inline uint32_t f_bits(float f) { uint32_t u; memcpy(&u, &f, sizeof u); return u; }
static inline uint64_t d_bits(double f) { uint64_t u; memcpy(&u, &f, sizeof u); return u; }
static inline int f_isnan(float x) { return x != x; }
static inline int d_isnan(double x) { return x != x; }
static inline int f_finite(float x) { return x == x && x - x == 0.0f; }
static inline int d_finite(double x) { return x == x && x - x == 0.0; }

/* Yuvarlama sinirlari (yalniz sonlu girdi): komsu binary32 ve ulp. */
static inline float f_next_up(float x) { /* x sonlu, x != +max */
  if (x == 0.0f) return bits_f(1u);
  uint32_t u = f_bits(x);
  return bits_f((x > 0.0f) ? u + 1u : u - 1u);
}
static inline float f_next_down(float x) { return -f_next_up(-x); }
static inline float f_ulp(float x) { float a = x < 0.0f ? -x : x; return f_next_up(a) - a; }

/* NzF(s) degismezi (src/sys/nzfloat.sats; "ya da NaN" her sinifta). */
static inline int inv_nz(float x) { return !(x == 0.0f); }             /* s >= 0 */
static inline int inv_pos(float x) { return inv_nz(x) && !(x <= 0.0f); } /* s >= 1 */
static inline int inv_geone(float x) { return inv_pos(x) && !(x < 1.0f); } /* s >= 2 */
static inline int inv_unit(float x) { return (0.0f <= x && x <= 1.0f) || f_isnan(x); } /* s = ~1 */
static inline int inv_nn(float x) { return 0.0f <= x || f_isnan(x); } /* s = ~2 */

#endif
