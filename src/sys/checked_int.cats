/* src/sys/checked_int.cats
   G20: isaretli tamsayi aritmetigi yalniz TIPTE kanitlanmis olarak var olur. CMake
   `_ATS_CCOMP_PRELUDE_USER_="sys/checked_int.cats"` tanimi bu dosyayi uretilen her C biriminde prelude CATS
   dosyalarindan SONRA dahil eder (patsopt ciktisi: `#ifdef _ATS_CCOMP_PRELUDE_USER_ / #include _ATS_CCOMP_PRELUDE_USER_`).
   src/sys/cprelude.h `-include` ile en basta gelir.

   1) Kanitli ilkeller (mp_proved_*_int): sys/bounded_int.hats bunlara `mac#` ile baglanir; islem kosulu baglama
      imzasindadir (toplam/fark/carpim/ters [INT_MIN, INT_MAX] icinde; bolme ve kalanda bolunen >= 0, bolen > 0), yani
      her cagri yerinde cozucu kosulu kanitlar. Kosul altinda C islemi tasmaz, sifira bolmez, INT_MIN / -1 yoktur:
      govdelerde denetim ve olumcul dal yoktur.
   2) Baglama kapisi: prelude'un int/lint/llint `+ - * / mod nmod neg abs succ pred` islemleri (g0 adlari; g1 adlari
      prelude'da g0 adlarina #define edilmistir) TANIMSIZ simgelere (mp_unproved_int_op_*) yonlendirilir. Kanitsiz bir
      int islemi (indekssiz g0 aritmetigi, dogrudan g1int_add, int islemi kullanan prelude sablonu) derlenir ama
      baglamada `undefined reference to mp_unproved_int_op_<islem>` hatasi verir: calisma zamani tasma denetimi ve
      exit(70) yolu yoktur, cunku hicbir ATS birimi bu yola ulasamaz. Kaynak duzeyindeki ikiz kapi
      scripts/check_tailcall.py T003'tur (src/ altindaki her birimin uretilen C'si).
   3) Kayan bolme: prelude'un float/double/ldouble bolmesi (atspre_g0float_div_*) de TANIMSIZ simgelere
      (mp_unproved_float_op_div_*) yonlendirilir. Tek sahip sys/nzfloat.dats kanitli ilkelleri mp_nzf_div_float /
      mp_nzf_div_double'i `mac#` ile cagirir; kosul (bolen sifir degil) orada tipte (NzF(s), s >= 0; pozitif FLit) ya
      da hemen onceki karsilastirmada kurulur, C'de denetim yoktur. Kaynak duzeyindeki ikiz kapi check_tailcall.py
      T004'tur; baglama-reddi testi tests/runtime/float_div_unproved.dats.
   Sinir: isaretsiz aritmetik, kayan toplama/cikarma/carpma ve prelude'un kendi .cats dosyalari icindeki islemler
   yonlendirilmez. */
#ifndef MINEPAINT_CHECKED_INT_CATS
#define MINEPAINT_CHECKED_INT_CATS

/* --- 1) Kanitli ilkeller (kosul ATS imzasinda: sys/bounded_int.hats) --- */
static inline atstype_int mp_proved_add_int(atstype_int x, atstype_int y) { return x + y; }
static inline atstype_int mp_proved_sub_int(atstype_int x, atstype_int y) { return x - y; }
static inline atstype_int mp_proved_mul_int(atstype_int x, atstype_int y) { return x * y; }
static inline atstype_int mp_proved_neg_int(atstype_int x) { return -x; }
static inline atstype_int mp_proved_div_int(atstype_int x, atstype_int y) { return x / y; }
static inline atstype_int mp_proved_nmod_int(atstype_int x, atstype_int y) { return x % y; }
static inline atstype_float mp_nzf_div_float(atstype_float a, atstype_float b) { return a / b; }
static inline atstype_double mp_nzf_div_double(atstype_double a, atstype_double b) { return a / b; }

/* --- 2) Baglama kapisi: bildirilir, hicbir yerde TANIMLANMAZ --- */
#define MP_UNPROVED_OPS(T, SFX)                                       \
  extern T mp_unproved_int_op_add_##SFX(T x, T y);                    \
  extern T mp_unproved_int_op_sub_##SFX(T x, T y);                    \
  extern T mp_unproved_int_op_mul_##SFX(T x, T y);                    \
  extern T mp_unproved_int_op_div_##SFX(T x, T y);                    \
  extern T mp_unproved_int_op_mod_##SFX(T x, T y);                    \
  extern T mp_unproved_int_op_neg_##SFX(T x);                         \
  extern T mp_unproved_int_op_abs_##SFX(T x);                         \
  extern T mp_unproved_int_op_succ_##SFX(T x);                        \
  extern T mp_unproved_int_op_pred_##SFX(T x);

MP_UNPROVED_OPS(atstype_int, int)
MP_UNPROVED_OPS(atstype_lint, lint)
MP_UNPROVED_OPS(atstype_llint, llint)

#undef MP_UNPROVED_OPS

#define atspre_g0int_add_int mp_unproved_int_op_add_int
#define atspre_g0int_sub_int mp_unproved_int_op_sub_int
#define atspre_g0int_mul_int mp_unproved_int_op_mul_int
#define atspre_g0int_div_int mp_unproved_int_op_div_int
#define atspre_g0int_mod_int mp_unproved_int_op_mod_int
#define atspre_g0int_nmod_int mp_unproved_int_op_mod_int
#define atspre_g0int_neg_int mp_unproved_int_op_neg_int
#define atspre_g0int_abs_int mp_unproved_int_op_abs_int
#define atspre_g0int_succ_int mp_unproved_int_op_succ_int
#define atspre_g0int_pred_int mp_unproved_int_op_pred_int

#define atspre_g0int_add_lint mp_unproved_int_op_add_lint
#define atspre_g0int_sub_lint mp_unproved_int_op_sub_lint
#define atspre_g0int_mul_lint mp_unproved_int_op_mul_lint
#define atspre_g0int_div_lint mp_unproved_int_op_div_lint
#define atspre_g0int_mod_lint mp_unproved_int_op_mod_lint
#define atspre_g0int_nmod_lint mp_unproved_int_op_mod_lint
#define atspre_g0int_neg_lint mp_unproved_int_op_neg_lint
#define atspre_g0int_abs_lint mp_unproved_int_op_abs_lint
#define atspre_g0int_succ_lint mp_unproved_int_op_succ_lint
#define atspre_g0int_pred_lint mp_unproved_int_op_pred_lint

#define atspre_g0int_add_llint mp_unproved_int_op_add_llint
#define atspre_g0int_sub_llint mp_unproved_int_op_sub_llint
#define atspre_g0int_mul_llint mp_unproved_int_op_mul_llint
#define atspre_g0int_div_llint mp_unproved_int_op_div_llint
#define atspre_g0int_mod_llint mp_unproved_int_op_mod_llint
#define atspre_g0int_nmod_llint mp_unproved_int_op_mod_llint
#define atspre_g0int_neg_llint mp_unproved_int_op_neg_llint
#define atspre_g0int_abs_llint mp_unproved_int_op_abs_llint
#define atspre_g0int_succ_llint mp_unproved_int_op_succ_llint
#define atspre_g0int_pred_llint mp_unproved_int_op_pred_llint

/* --- 3) Kayan bolme baglama kapisi (yalniz sys/nzfloat.dats kanitli ilkelleri kullanir) --- */
extern atstype_float mp_unproved_float_op_div_float(atstype_float x, atstype_float y);
extern atstype_double mp_unproved_float_op_div_double(atstype_double x, atstype_double y);
extern atstype_ldouble mp_unproved_float_op_div_ldouble(atstype_ldouble x, atstype_ldouble y);
#define atspre_g0float_div_float mp_unproved_float_op_div_float
#define atspre_g0float_div_double mp_unproved_float_op_div_double
#define atspre_g0float_div_ldouble mp_unproved_float_op_div_ldouble

#endif /* MINEPAINT_CHECKED_INT_CATS */
