/* tests/proofs/nzfloat.c
   src/sys/nzfloat.dats kurucularinin son kosullari, patsopt'un URETTIGI C uzerinde (bu dosya uretilen birimi
   dogrudan #include eder; ayna yok). Her girdi tum bit desenlerinde belirlenimsizdir; yalniz ATS imzasindaki tip
   degismezi varsayilir (her islevde yorumda yazili). FLit literal argumani: tablo etiketi i (0 <= i < FLIT_COUNT;
   FLit(n, d) tipinin tum degerleri) ve imzanin statik kisiti (n > 0, n >= 0, n1*d2 < n2*d1) FLIT_NUM/FLIT_DEN
   uzerinden. */
#include "proof.h"
#include "sys_nzfloat_dats.c"

typedef __typeof__(S_posf_gt_test(0.0f, TAG(0))) bool_nzf;
typedef __typeof__(S_float_trunc_try(0.0f, 0)) bool_int;
typedef __typeof__(S_posf_plus_half(1.0f, 1.0f)) flt_nzf;
typedef __typeof__(S_dbl_range_div(0.0, 0.0)) range_dbl;

static unsigned lit_any(void) {
  unsigned i = nondet_uint();
  MP_ASSUME_TYPE(i < FLIT_COUNT);
  return i;
}
static unsigned lit_pos(void) { /* {n,d:pos} */
  unsigned i = lit_any();
  MP_ASSUME_TYPE(FLIT_NUM[i] > 0);
  return i;
}
static unsigned lit_nat(void) { /* {n:nat}{d:pos} */
  unsigned i = lit_any();
  MP_ASSUME_TYPE(FLIT_NUM[i] >= 0);
  return i;
}
static float nzf_pos(void) { /* NzF(s), s >= 1: zayif olan s = 1 degismezi (s >= 2 bunu da saglar) */
  float x = nondet_float();
  MP_ASSUME_TYPE(inv_pos(x));
  return x;
}

/* ---- Literal tablosu (G03f'in ispat ikizi) ----
   v, n/d'nin en yakina (esitlikte cift) yuvarlanmis binary degeri mi? Tam tamsayi aritmetigiyle: v = M * 2^E
   (normal; M tam anlamli), |n|/d aralik [ (4M - lo)/4 * 2^E, (4M + 2)/4 * 2^E ] icinde olmali (lo = 1, M 2'nin kuvveti
   ve alttaki komsu yarim aralikta ise; degilse 2); sinirda esitlik (yari yol) yalniz M cift ise kabul. */
static int rounds_to(long long n, long long d, int neg, int is_zero, long long M, int E, int pow2) {
  if (n == 0) return is_zero && !neg;
  if (is_zero || neg != (n < 0)) return 0;
  __int128 an = n < 0 ? -(__int128)n : (__int128)n;
  __int128 lhs, lo_b, hi_b;
  long long lo = pow2 ? 1 : 2;
  if (E <= 0) {
    if (E < -100) return 0;
    lhs = (an * 4) << (-E);
    lo_b = (__int128)d * (4 * M - lo);
    hi_b = (__int128)d * (4 * M + 2);
  } else {
    if (E > 20) return 0;
    lhs = an * 4;
    lo_b = ((__int128)d * (4 * M - lo)) << E;
    hi_b = ((__int128)d * (4 * M + 2)) << E;
  }
  if (lhs < lo_b || lhs > hi_b) return 0;
  if (lhs == lo_b || lhs == hi_b) return (M & 1) == 0;
  return 1;
}
static int f_is_rounded(float v, long long n, long long d) {
  uint32_t u = f_bits(v);
  int neg = (int)(u >> 31);
  uint32_t e = (u >> 23) & 0xffu, m = u & 0x7fffffu;
  if (e == 0xffu) return 0;
  if (e == 0) return rounds_to(n, d, neg, m == 0, (long long)m, -149, 0);
  return rounds_to(n, d, neg, 0, (long long)(m | 0x800000u), (int)e - 150, m == 0 && e > 1);
}
static int d_is_rounded(double v, long long n, long long d) {
  uint64_t u = d_bits(v);
  int neg = (int)(u >> 63);
  uint64_t e = (u >> 52) & 0x7ffu, m = u & 0xfffffffffffffull;
  if (e == 0x7ffu) return 0;
  if (e == 0) return rounds_to(n, d, neg, m == 0, (long long)m, -1074, 0);
  return rounds_to(n, d, neg, 0, (long long)(m | 0x10000000000000ull), (int)e - 1075, m == 0 && e > 1);
}

/* flit_val(l) = n/d'nin binary32 yuvarlamasi; flit_dval(l) = binary64 yuvarlamasi; isaret n'ninki; n = 0 -> +0. */
void p_flit_values(void) {
  unsigned i = lit_any();
  float v = S_flit_val(TAG(i));
  double dv = L_sys_nzfloat__flit_dval(TAG(i));
  MP_CHECK(f_is_rounded(v, FLIT_NUM[i], FLIT_DEN[i]), "flit_val(l) == binary32 RN(n/d)");
  MP_CHECK(d_is_rounded(dv, FLIT_NUM[i], FLIT_DEN[i]), "flit_dval(l) == binary64 RN(n/d)");
  MP_CHECK(FLIT_DEN[i] > 0, "FLit d > 0");
  MP_END();
}

/* Tablo binary32'de ve binary64'te kesin artan (G03f sira olgusu); posf_span'in dayandigi sira korunur. */
void p_flit_order(void) {
  unsigned i = lit_any(), j = lit_any();
  MP_ASSUME_TYPE(i < j);
  MP_CHECK((__int128)FLIT_NUM[i] * FLIT_DEN[j] < (__int128)FLIT_NUM[j] * FLIT_DEN[i], "tablo tam deger sirasi");
  MP_CHECK(S_flit_val(TAG(i)) < S_flit_val(TAG(j)), "binary32 kesin artan");
  MP_CHECK(L_sys_nzfloat__flit_dval(TAG(i)) < L_sys_nzfloat__flit_dval(TAG(j)), "binary64 kesin artan");
  MP_END();
}

void p_posf_lit(void) { /* {n,d:pos} -> NzF(1) */
  unsigned i = lit_pos();
  float r = S_posf_lit(TAG(i));
  MP_CHECK(inv_pos(r) && !f_isnan(r), "posf_lit: NzF(1), NaN degil");
  MP_END();
}

void p_posf_of_pos(void) { /* {n:pos | n <= 2^24} -> NzF(2), kesin */
  int n = nondet_int();
  MP_ASSUME_TYPE(n >= 1 && n <= 16777216);
  float r = S_posf_of_pos(n);
  MP_CHECK(inv_geone(r) && !f_isnan(r), "posf_of_pos: NzF(2), NaN degil");
  MP_CHECK((double)r == (double)n, "posf_of_pos: donusum kesin");
  MP_END();
}

void p_posf_floor(void) { /* x: float (her deger), lo: {n,d:pos} -> NzF(1) */
  float x = nondet_float();
  unsigned i = lit_pos();
  MP_CHECK(inv_pos(S_posf_floor(x, TAG(i))), "posf_floor: NzF(1)");
  MP_END();
}

void p_geone_floor(void) {
  float x = nondet_float();
  MP_CHECK(inv_geone(S_geone_floor(x)), "geone_floor: NzF(2)");
  MP_END();
}

void p_posf_cap(void) { /* x: NzF(s>=1), hi: {n,d:pos} -> NzF(1) */
  float x = nzf_pos();
  unsigned i = lit_pos();
  MP_CHECK(inv_pos(S_posf_cap(x, TAG(i))), "posf_cap: NzF(1)");
  MP_END();
}

void p_posf_clamp(void) { /* x: float, lo, hi: {n,d:pos} -> NzF(1) */
  float x = nondet_float();
  unsigned i = lit_pos(), j = lit_pos();
  MP_CHECK(inv_pos(S_posf_clamp(x, TAG(i), TAG(j))), "posf_clamp: NzF(1)");
  MP_END();
}

void p_posf_span(void) { /* {d1,d2:pos | n1*d2 < n2*d1} -> NzF(1) */
  unsigned i = lit_any(), j = lit_any();
  MP_ASSUME_TYPE((__int128)FLIT_NUM[i] * FLIT_DEN[j] < (__int128)FLIT_NUM[j] * FLIT_DEN[i]);
  float r = S_posf_span(TAG(i), TAG(j));
  MP_CHECK(inv_pos(r) && !f_isnan(r), "posf_span: NzF(1), NaN degil");
  MP_END();
}

void p_geone_affine(void) { /* a: NzF(s1>=1), x: NzF(s2>=2) -> NzF(2) */
  float a = nzf_pos();
  float x = nondet_float();
  MP_ASSUME_TYPE(inv_geone(x));
  MP_CHECK(inv_geone(S_geone_affine(a, x)), "geone_affine: NzF(2)");
  MP_END();
}

void p_unitf_clamp(void) {
  float x = nondet_float();
  MP_CHECK(inv_unit(S_unitf_clamp(x)), "unitf_clamp: UnitF");
  MP_END();
}

void p_nnf_floor0(void) {
  float x = nondet_float();
  MP_CHECK(inv_nn(S_nnf_floor0(x)), "nnf_floor0: NnF");
  MP_END();
}

void p_nnf_abs(void) { /* x: her float -> NnF */
  float x = nondet_float();
  MP_CHECK(inv_nn(S_nnf_abs(x)), "nnf_abs: NnF");
  MP_END();
}

void p_posf_lit_plus(void) { /* l: {n,d:pos}, x: NnF -> NzF(1) */
  unsigned i = lit_pos();
  float x = nondet_float();
  MP_ASSUME_TYPE(inv_nn(x));
  MP_CHECK(inv_pos(S_posf_lit_plus(TAG(i), x)), "posf_lit_plus: NzF(1)");
  MP_END();
}

void p_posf_ratio(void) { /* a, b: NzF(s>=1) -> NnF; bolen sifir degil (--float-div-by-zero-check) */
  float a = nzf_pos(), b = nzf_pos();
  MP_CHECK(inv_nn(S_posf_ratio(a, b)), "posf_ratio: NnF");
  MP_END();
}

void p_posf_aa_opt(void) { /* r: NzF(s>=1), h: UnitF -> NzF(1); ic bolen 2.0f */
  float r = nzf_pos();
  float h = nondet_float();
  MP_ASSUME_TYPE(inv_unit(h));
  MP_CHECK(inv_pos(S_posf_aa_opt(r, h)), "posf_aa_opt: NzF(1)");
  MP_END();
}

void p_posf_plus_half(void) { /* a, m: NzF(s>=1) -> @(float, NzF(1)) */
  float a = nzf_pos(), m = nzf_pos();
  flt_nzf r = S_posf_plus_half(a, m);
  MP_CHECK(inv_pos(r.atslab__1), "posf_plus_half: ikinci bilesen NzF(1)");
  MP_END();
}

void p_posf_gt_test(void) { /* {n:nat}{d:pos}; iki kolda da NzF(1); dogru kolda deger x */
  float x = nondet_float();
  unsigned i = lit_nat();
  bool_nzf r = S_posf_gt_test(x, TAG(i));
  MP_CHECK(inv_pos(r.atslab__1), "posf_gt_test: NzF(1)");
  MP_CHECK(r.atslab__0 == (x > S_flit_val(TAG(i))), "posf_gt_test: bool == (x > k)");
  MP_CHECK(!r.atslab__0 || f_bits(r.atslab__1) == f_bits(x), "posf_gt_test: dogru kolda x");
  MP_END();
}

void p_posf_le_test(void) { /* {n:nat}{d:pos} */
  float x = nondet_float();
  unsigned i = lit_nat();
  bool_nzf r = S_posf_le_test(x, TAG(i));
  MP_CHECK(inv_pos(r.atslab__1), "posf_le_test: NzF(1)");
  MP_CHECK(r.atslab__0 == (x <= S_flit_val(TAG(i))), "posf_le_test: bool == (x <= k)");
  MP_CHECK(r.atslab__0 || f_bits(r.atslab__1) == f_bits(x), "posf_le_test: yanlis kolda x");
  MP_END();
}

void p_posf_lt_test(void) { /* {n,d:pos} */
  float x = nondet_float();
  unsigned i = lit_pos();
  bool_nzf r = S_posf_lt_test(x, TAG(i));
  MP_CHECK(inv_pos(r.atslab__1), "posf_lt_test: NzF(1)");
  MP_CHECK(r.atslab__0 == (x < S_flit_val(TAG(i))), "posf_lt_test: bool == (x < k)");
  MP_CHECK(r.atslab__0 || f_bits(r.atslab__1) == f_bits(x), "posf_lt_test: yanlis kolda x");
  MP_END();
}

void p_nzf_eq0_test(void) {
  float x = nondet_float();
  bool_nzf r = S_nzf_eq0_test(x);
  MP_CHECK(inv_nz(r.atslab__1), "nzf_eq0_test: NzF(0)");
  MP_CHECK(r.atslab__0 == (x == 0.0f), "nzf_eq0_test: bool == (x = 0)");
  MP_END();
}

void p_nzf_diff_test(void) { /* olgu (a): x0 != x1 -> x1 - x0 != 0 (alt normaller acik) */
  float x1 = nondet_float(), x0 = nondet_float();
  bool_nzf r = S_nzf_diff_test(x1, x0);
  MP_CHECK(inv_nz(r.atslab__1), "nzf_diff_test: NzF(0)");
  MP_CHECK(r.atslab__0 == (x0 == x1), "nzf_diff_test: bool == (x0 = x1)");
  MP_END();
}

void p_nzf_val(void) {
  float x = nondet_float();
  MP_CHECK(f_bits(S_nzf_val(x)) == f_bits(x), "nzf_val: kimlik");
  MP_END();
}

/* Bolme: --float-div-by-zero-check her `/` icin bolen != +-0 iddiasini uretir (mp_nzf_div_* govdeleri). */
void p_nzf_div(void) { /* b: NzF(s), s >= 0 */
  float a = nondet_float(), b = nondet_float();
  MP_ASSUME_TYPE(inv_nz(b));
  (void)S_nzf_div(a, b); /* ozellik: govdedeki `/` icin --float-div-by-zero-check */
  MP_END();
}

void p_dlit_div(void) { /* {n,d:pos} */
  double a = nondet_double();
  unsigned i = lit_pos();
  double r = S_dlit_div(a, TAG(i));
  (void)r;
  MP_END();
}

void p_unitf_compl(void) { /* h: UnitF */
  float h = nondet_float();
  MP_ASSUME_TYPE(inv_unit(h));
  MP_CHECK(inv_unit(S_unitf_compl(h)), "unitf_compl: 1 - h UnitF");
  MP_END();
}

void p_unitf_recip(void) { /* d: NzF(s), s >= 2; bolme sifira bolme denetimi (--float-div-by-zero-check) altinda */
  float d = nondet_float();
  MP_ASSUME_TYPE(inv_geone(d));
  MP_CHECK(inv_unit(S_unitf_recip(d)), "unitf_recip: 1 / d UnitF");
  MP_END();
}

void p_dbl_div_ge1(void) { /* her num, den; sifira bolme yok (--float-div-by-zero-check) */
  double num = nondet_double(), den = nondet_double();
  double r = S_dbl_div_ge1(num, den);
  /* den >= 1 kolunda govde tam olarak num / den'dir; bunun ikinci bir bolme devresiyle esitligi CBMC'de 600 s'de bitmez
     (iki 53 bit bolme; proofs.list notlarindaki bolme zorlugu). Denetlenen: sifira bolme yok (her kol), den >= 1 degilse
     (NaN dahil) sonuc num, den = 1 iken sonuc num. */
  if (!(den >= 1.0) || den == 1.0)
    MP_CHECK(r == num || (r != r && num != num), "dbl_div_ge1: den >= 1 degil ya da den = 1 -> num");
  MP_END();
}

void p_dbl_range_div(void) { /* her num, range */
  double num = nondet_double(), range = nondet_double();
  range_dbl r = S_dbl_range_div(num, range);
  size_t tag = (size_t)r.atslab__0; /* DRange: RangePos = 0, RangeNonPos = 1, RangeNaN = 2 (bildirim sirasi) */
  MP_CHECK(tag == 0 ? range > 0.0 : tag == 1 ? range <= 0.0 : (tag == 2 && d_isnan(range)),
           "dbl_range_div: kol <-> aralik sinifi");
  /* Bolen: RangeNonPos'ta 1.0 (num / 1.0 == num, bit bit), digerlerinde range (NaN kolunda sonuc NaN). */
  MP_CHECK(tag != 1 || d_bits(r.atslab__1) == d_bits(num) || (d_isnan(num) && d_isnan(r.atslab__1)),
           "dbl_range_div: range <= 0 -> num / 1.0 == num");
  MP_CHECK(tag != 2 || d_isnan(r.atslab__1), "dbl_range_div: NaN aralik -> NaN");
  MP_END();
}

/* Kayan -> tamsayi: --conversion-check her (int)x donusumunun tanimli oldugunu (sonlu, aralikta) iddia eder. */
void p_float_trunc_try(void) { /* {m:nat | m <= 2^24} */
  float x = nondet_float();
  int m = nondet_int();
  MP_ASSUME_TYPE(m >= 0 && m <= 16777216);
  bool_int r = S_float_trunc_try(x, m);
  int in = x >= -(float)m && x <= (float)m;
  int k = r.atslab__1;
  MP_CHECK(r.atslab__0 == in, "float_trunc_try: kabul <-> -m <= x <= m");
  MP_CHECK(-m <= k && k <= m, "float_trunc_try: sonuc [-m, m]");
  MP_CHECK(r.atslab__0 || k == 0, "float_trunc_try: ret 0");
  MP_CHECK(!r.atslab__0 || (x >= 0.0f ? ((double)k <= x && x < (double)k + 1.0)
                                       : ((double)k >= x && x > (double)k - 1.0)),
           "float_trunc_try: kabulde sifira dogru kesme");
  MP_END();
}

/* Taban: floorf(x) sonlu ve [-m, m]'deyse floor(x); taban artik sys/fmath.dats fm_floorf (ATS kodu, CBMC uretilen C uzerinde denetler). m <= 2^30 + 1024. */
void p_float_floor_try(void) { /* {m:nat | m <= 2^30 + 1024} */
  float x = nondet_float();
  int m = nondet_int();
  MP_ASSUME_TYPE(m >= 0 && m <= 1073742848);
  bool_int r = S_float_floor_try(x, m);
  int k = r.atslab__1;
  /* floor(x) in [-m, m] <-> -m <= x < m + 1 (double'da kesin: m <= 2^30 + 1024); NaN disinda her x (+-inf dahil) */
  int in = (double)x >= -(double)m && (double)x < (double)m + 1.0;
  MP_CHECK(-m <= k && k <= m, "float_floor_try: sonuc [-m, m]");
  MP_CHECK(r.atslab__0 || k == 0, "float_floor_try: ret 0");
  MP_CHECK(!r.atslab__0 || ((double)k <= x && x < (double)k + 1.0), "float_floor_try: kabulde taban (k <= x < k + 1)");
  MP_CHECK(!(f_isnan(x)) || !r.atslab__0, "float_floor_try: NaN reddedilir");
  MP_CHECK(f_isnan(x) || r.atslab__0 == in, "float_floor_try: kabul <-> floor(x) in [-m, m]");
  MP_END();
}

/* Doyurmali taban: NaN -> (false, 0); floor(x) < -m -> -m; floor(x) > m -> m; degilse floor(x). m <= 2^30 + 1024. */
void p_float_floor_sat(void) { /* {m:nat | m <= 2^30 + 1024} */
  float x = nondet_float();
  int m = nondet_int();
  MP_ASSUME_TYPE(m >= 0 && m <= 1073742848);
  bool_int r = S_float_floor_sat(x, m);
  int k = r.atslab__1;
  MP_CHECK(-m <= k && k <= m, "float_floor_sat: sonuc [-m, m]");
  MP_CHECK(r.atslab__0 == !f_isnan(x), "float_floor_sat: bool <-> NaN degil");
  MP_CHECK(!f_isnan(x) || k == 0, "float_floor_sat: NaN -> 0");
  MP_CHECK(f_isnan(x) || !((double)x < -(double)m) || k == -m, "float_floor_sat: x < -m -> -m");
  MP_CHECK(f_isnan(x) || !((double)x >= (double)m + 1.0) || k == m, "float_floor_sat: floor(x) > m -> m");
  MP_CHECK(f_isnan(x) || !((double)x >= -(double)m && (double)x < (double)m + 1.0) || ((double)k <= x && x < (double)k + 1.0),
           "float_floor_sat: aralikta taban");
  MP_END();
}

void p_float_trunc_sat(void) { /* {hi:pos | hi <= 2^24} */
  float x = nondet_float();
  int hi = nondet_int();
  MP_ASSUME_TYPE(hi >= 1 && hi <= 16777216);
  int k = S_float_trunc_sat(x, hi);
  MP_CHECK(0 <= k && k <= hi, "float_trunc_sat: sonuc [0, hi]");
  MP_CHECK(!(x >= (float)hi) || k == hi, "float_trunc_sat: x >= hi -> hi");
  MP_CHECK(!(x < 0.0f || f_isnan(x)) || k == 0, "float_trunc_sat: x < 0 ya da NaN -> 0");
  MP_CHECK(!(x >= 0.0f && x < (float)hi) || ((double)k <= x && x < (double)k + 1.0), "float_trunc_sat: aralikta kesme");
  MP_END();
}
