/* src/sys/checked_int.cats
   G20: isaretli tamsayi tasmasi sessizce sarmaz. CMake `_ATS_CCOMP_PRELUDE_USER_="sys/checked_int.cats"`
   tanimi bu dosyayi uretilen her C biriminde prelude CATS dosyalarindan SONRA dahil eder
   (patsopt ciktisi: `#ifdef _ATS_CCOMP_PRELUDE_USER_ / #include _ATS_CCOMP_PRELUDE_USER_`). Buradaki
   #define'lar prelude'un int/lint/llint `+ - * / mod nmod neg abs succ pred` islemlerini (g0 adlari;
   g1 adlari prelude'da g0 adlarina #define edilmistir) __builtin_*_overflow kullanan denetimli
   fonksiyonlara yonlendirir. Tasma, sifira bolme ve MIN / -1 durumunda stderr'e tek yapilandirilmis satir
   (`"event":"int_overflow"`, op ve islenenler) yazilir ve surec exit(70) ile biter (anth_die_c ile ayni).
   src/sys/cprelude.h `-include` ile en basta gelir (MP_NORETURN, stdio, stdlib oradan).
   Sinir: calisma zamani denetimidir; isaretsiz ve kayan nokta aritmetigi ile prelude'un kendi .cats
   dosyalari icindeki islemler yonlendirilmez. */
#ifndef MINEPAINT_CHECKED_INT_CATS
#define MINEPAINT_CHECKED_INT_CATS

#include <limits.h>

MP_NORETURN static inline void mp_int_overflow(const char *op, long long a, long long b) {
  fprintf(stderr,
          "{\"level\":\"fatal\",\"event\":\"int_overflow\",\"status\":\"failed\",\"op\":\"%s\",\"a\":%lld,\"b\":%lld}\n",
          op, a, b);
  exit(70);
}

#define MP_CHECKED_BIN(T, SFX, MIN)                                                          \
  static inline T mp_checked_add_##SFX(T x, T y) {                                           \
    T r;                                                                                     \
    if (__builtin_add_overflow(x, y, &r)) mp_int_overflow("add_" #SFX, x, y);                \
    return r;                                                                                \
  }                                                                                          \
  static inline T mp_checked_sub_##SFX(T x, T y) {                                           \
    T r;                                                                                     \
    if (__builtin_sub_overflow(x, y, &r)) mp_int_overflow("sub_" #SFX, x, y);                \
    return r;                                                                                \
  }                                                                                          \
  static inline T mp_checked_mul_##SFX(T x, T y) {                                           \
    T r;                                                                                     \
    if (__builtin_mul_overflow(x, y, &r)) mp_int_overflow("mul_" #SFX, x, y);                \
    return r;                                                                                \
  }                                                                                          \
  static inline T mp_checked_div_##SFX(T x, T y) {                                           \
    if (y == 0 || (x == MIN && y == -1)) mp_int_overflow("div_" #SFX, x, y);                 \
    return x / y;                                                                            \
  }                                                                                          \
  static inline T mp_checked_mod_##SFX(T x, T y) {                                           \
    if (y == 0 || (x == MIN && y == -1)) mp_int_overflow("mod_" #SFX, x, y);                 \
    return x % y;                                                                            \
  }                                                                                          \
  static inline T mp_checked_neg_##SFX(T x) {                                                \
    if (x == MIN) mp_int_overflow("neg_" #SFX, x, 0);                                        \
    return -x;                                                                               \
  }                                                                                          \
  static inline T mp_checked_abs_##SFX(T x) {                                                \
    if (x == MIN) mp_int_overflow("abs_" #SFX, x, 0);                                        \
    return x >= 0 ? x : -x;                                                                  \
  }                                                                                          \
  static inline T mp_checked_succ_##SFX(T x) {                                               \
    T r;                                                                                     \
    if (__builtin_add_overflow(x, (T)1, &r)) mp_int_overflow("succ_" #SFX, x, 1);            \
    return r;                                                                                \
  }                                                                                          \
  static inline T mp_checked_pred_##SFX(T x) {                                               \
    T r;                                                                                     \
    if (__builtin_sub_overflow(x, (T)1, &r)) mp_int_overflow("pred_" #SFX, x, 1);            \
    return r;                                                                                \
  }

MP_CHECKED_BIN(atstype_int, int, INT_MIN)
MP_CHECKED_BIN(atstype_lint, lint, LONG_MIN)
MP_CHECKED_BIN(atstype_llint, llint, LLONG_MIN)

#undef MP_CHECKED_BIN

/* Yonlendirme: prelude fonksiyonlari tanimlandiktan sonra adlari denetimli surumlere esler. */
#define atspre_g0int_add_int mp_checked_add_int
#define atspre_g0int_sub_int mp_checked_sub_int
#define atspre_g0int_mul_int mp_checked_mul_int
#define atspre_g0int_div_int mp_checked_div_int
#define atspre_g0int_mod_int mp_checked_mod_int
#define atspre_g0int_nmod_int mp_checked_mod_int
#define atspre_g0int_neg_int mp_checked_neg_int
#define atspre_g0int_abs_int mp_checked_abs_int
#define atspre_g0int_succ_int mp_checked_succ_int
#define atspre_g0int_pred_int mp_checked_pred_int

#define atspre_g0int_add_lint mp_checked_add_lint
#define atspre_g0int_sub_lint mp_checked_sub_lint
#define atspre_g0int_mul_lint mp_checked_mul_lint
#define atspre_g0int_div_lint mp_checked_div_lint
#define atspre_g0int_mod_lint mp_checked_mod_lint
#define atspre_g0int_nmod_lint mp_checked_mod_lint
#define atspre_g0int_neg_lint mp_checked_neg_lint
#define atspre_g0int_abs_lint mp_checked_abs_lint
#define atspre_g0int_succ_lint mp_checked_succ_lint
#define atspre_g0int_pred_lint mp_checked_pred_lint

#define atspre_g0int_add_llint mp_checked_add_llint
#define atspre_g0int_sub_llint mp_checked_sub_llint
#define atspre_g0int_mul_llint mp_checked_mul_llint
#define atspre_g0int_div_llint mp_checked_div_llint
#define atspre_g0int_mod_llint mp_checked_mod_llint
#define atspre_g0int_nmod_llint mp_checked_mod_llint
#define atspre_g0int_neg_llint mp_checked_neg_llint
#define atspre_g0int_abs_llint mp_checked_abs_llint
#define atspre_g0int_succ_llint mp_checked_succ_llint
#define atspre_g0int_pred_llint mp_checked_pred_llint

#endif /* MINEPAINT_CHECKED_INT_CATS */
