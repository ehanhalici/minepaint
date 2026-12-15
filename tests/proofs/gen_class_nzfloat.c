/* tests/proofs/gen_class_nzfloat.c -- URETILDI, ELLE DUZENLEMEYIN.
   Uretici: scripts/gen_class_harness.py; kaynak src/sys/nzfloat.sats sha256 992058768849be5f5f88db5afdede9e317c9414098faa9fb28337fe929785806.
   Sinifli float donduren her kurucu icin: argumanlar yalniz imzadaki tip degismeziyle (MP_ASSUME_TYPE)
   kisitli belirlenimsiz degerler, sonuc imzadaki donus sinifinin degismezini saglar (MP_CHECK). Ek
   ozellikler elle yazilmis kosumlardadir (nzfloat.c, fmath_exact.c). Yeniden uret:
   python3 scripts/gen_class_harness.py (scripts/check_proof_coverage.py K004 bayatligi reddeder). */
#include "proof.h"
#include "sys_nzfloat_dats.c"

/* fun posf_lit{n,d:pos}(l: FLit(n, d)):<> NzF(1) */
void g_posf_lit(void) {
  unsigned a_l = nondet_uint();
  MP_ASSUME_TYPE(a_l < FLIT_COUNT); /* l: FLit(n, d) */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_l]) > ((__int128)0)); /* n > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_l]) > ((__int128)0)); /* d > 0 */
  __typeof__(S_posf_lit(TAG(a_l))) r = S_posf_lit(TAG(a_l));
  MP_CHECK(inv_pos(r), "posf_lit: sonuc NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_of_pos{n:pos | n <= 16777216}(n: int(n)):<> NzF(2) */
void g_posf_of_pos(void) {
  int a_n = nondet_int();
  MP_ASSUME_TYPE(((__int128)a_n) > ((__int128)0)); /* n > 0 */
  MP_ASSUME_TYPE(((__int128)a_n) <= ((__int128)16777216)); /* n <= 16777216 */
  __typeof__(S_posf_of_pos(a_n)) r = S_posf_of_pos(a_n);
  MP_CHECK(inv_geone(r), "posf_of_pos: sonuc NzF(2) (imzadan)");
  MP_END();
}

/* fun posf_floor{n,d:pos}(x: float, lo: FLit(n, d)):<> NzF(1) */
void g_posf_floor(void) {
  float a_x = nondet_float();
  unsigned a_lo = nondet_uint();
  MP_ASSUME_TYPE(a_lo < FLIT_COUNT); /* lo: FLit(n, d) */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_lo]) > ((__int128)0)); /* n > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_lo]) > ((__int128)0)); /* d > 0 */
  __typeof__(S_posf_floor(a_x, TAG(a_lo))) r = S_posf_floor(a_x, TAG(a_lo));
  MP_CHECK(inv_pos(r), "posf_floor: sonuc NzF(1) (imzadan)");
  MP_END();
}

/* fun geone_floor(x: float):<> NzF(2) */
void g_geone_floor(void) {
  float a_x = nondet_float();
  __typeof__(S_geone_floor(a_x)) r = S_geone_floor(a_x);
  MP_CHECK(inv_geone(r), "geone_floor: sonuc NzF(2) (imzadan)");
  MP_END();
}

/* fun posf_cap{s:int | s >= 1}{n,d:pos}(x: NzF(s), hi: FLit(n, d)):<> NzF(1) */
void g_posf_cap(void) {
  float a_x = nondet_float();
  unsigned a_hi = nondet_uint();
  MP_ASSUME_TYPE(inv_pos(a_x)); /* x: NzF(s) */
  MP_ASSUME_TYPE(a_hi < FLIT_COUNT); /* hi: FLit(n, d) */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_hi]) > ((__int128)0)); /* n > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_hi]) > ((__int128)0)); /* d > 0 */
  __typeof__(S_posf_cap(a_x, TAG(a_hi))) r = S_posf_cap(a_x, TAG(a_hi));
  MP_CHECK(inv_pos(r), "posf_cap: sonuc NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_clamp{n1,d1,n2,d2:pos}(x: float, lo: FLit(n1, d1), hi: FLit(n2, d2)):<> NzF(1) */
void g_posf_clamp(void) {
  float a_x = nondet_float();
  unsigned a_lo = nondet_uint();
  unsigned a_hi = nondet_uint();
  MP_ASSUME_TYPE(a_lo < FLIT_COUNT); /* lo: FLit(n1, d1) */
  MP_ASSUME_TYPE(a_hi < FLIT_COUNT); /* hi: FLit(n2, d2) */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_lo]) > ((__int128)0)); /* n1 > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_lo]) > ((__int128)0)); /* d1 > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_hi]) > ((__int128)0)); /* n2 > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_hi]) > ((__int128)0)); /* d2 > 0 */
  __typeof__(S_posf_clamp(a_x, TAG(a_lo), TAG(a_hi))) r = S_posf_clamp(a_x, TAG(a_lo), TAG(a_hi));
  MP_CHECK(inv_pos(r), "posf_clamp: sonuc NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_span{n1,n2:int}{d1,d2:pos | n1 * d2 < n2 * d1}(lo: FLit(n1, d1), hi: FLit(n2, d2)):<> NzF(1) */
void g_posf_span(void) {
  unsigned a_lo = nondet_uint();
  unsigned a_hi = nondet_uint();
  MP_ASSUME_TYPE(a_lo < FLIT_COUNT); /* lo: FLit(n1, d1) */
  MP_ASSUME_TYPE(a_hi < FLIT_COUNT); /* hi: FLit(n2, d2) */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_lo]) > ((__int128)0)); /* d1 > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_hi]) > ((__int128)0)); /* d2 > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_lo]) * ((__int128)FLIT_DEN[a_hi]) < ((__int128)FLIT_NUM[a_hi]) * ((__int128)FLIT_DEN[a_lo])); /* n1 * d2 < n2 * d1 */
  __typeof__(S_posf_span(TAG(a_lo), TAG(a_hi))) r = S_posf_span(TAG(a_lo), TAG(a_hi));
  MP_CHECK(inv_pos(r), "posf_span: sonuc NzF(1) (imzadan)");
  MP_END();
}

/* fun geone_affine{s1,s2:int | s1 >= 1; s2 >= 2}(a: NzF(s1), x: NzF(s2)):<> NzF(2) */
void g_geone_affine(void) {
  float a_a = nondet_float();
  float a_x = nondet_float();
  MP_ASSUME_TYPE(inv_pos(a_a)); /* a: NzF(s1) */
  MP_ASSUME_TYPE(inv_geone(a_x)); /* x: NzF(s2) */
  __typeof__(S_geone_affine(a_a, a_x)) r = S_geone_affine(a_a, a_x);
  MP_CHECK(inv_geone(r), "geone_affine: sonuc NzF(2) (imzadan)");
  MP_END();
}

/* fun unitf_clamp(x: float):<> UnitF */
void g_unitf_clamp(void) {
  float a_x = nondet_float();
  __typeof__(S_unitf_clamp(a_x)) r = S_unitf_clamp(a_x);
  MP_CHECK(inv_unit(r), "unitf_clamp: sonuc UnitF (imzadan)");
  MP_END();
}

/* fun nnf_floor0(x: float):<> NnF */
void g_nnf_floor0(void) {
  float a_x = nondet_float();
  __typeof__(S_nnf_floor0(a_x)) r = S_nnf_floor0(a_x);
  MP_CHECK(inv_nn(r), "nnf_floor0: sonuc NnF (imzadan)");
  MP_END();
}

/* fun unitf_compl(h: UnitF):<> UnitF */
void g_unitf_compl(void) {
  float a_h = nondet_float();
  MP_ASSUME_TYPE(inv_unit(a_h)); /* h: UnitF */
  __typeof__(S_unitf_compl(a_h)) r = S_unitf_compl(a_h);
  MP_CHECK(inv_unit(r), "unitf_compl: sonuc UnitF (imzadan)");
  MP_END();
}

/* fun unitf_recip{s:int | s >= 2}(d: NzF(s)):<> UnitF */
void g_unitf_recip(void) {
  float a_d = nondet_float();
  MP_ASSUME_TYPE(inv_geone(a_d)); /* d: NzF(s) */
  __typeof__(S_unitf_recip(a_d)) r = S_unitf_recip(a_d);
  MP_CHECK(inv_unit(r), "unitf_recip: sonuc UnitF (imzadan)");
  MP_END();
}

/* fun nnf_abs(x: float):<> NnF */
void g_nnf_abs(void) {
  float a_x = nondet_float();
  __typeof__(S_nnf_abs(a_x)) r = S_nnf_abs(a_x);
  MP_CHECK(inv_nn(r), "nnf_abs: sonuc NnF (imzadan)");
  MP_END();
}

/* fun posf_lit_plus{n,d:pos}(l: FLit(n, d), x: NnF):<> NzF(1) */
void g_posf_lit_plus(void) {
  unsigned a_l = nondet_uint();
  float a_x = nondet_float();
  MP_ASSUME_TYPE(a_l < FLIT_COUNT); /* l: FLit(n, d) */
  MP_ASSUME_TYPE(inv_nn(a_x)); /* x: NnF */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_l]) > ((__int128)0)); /* n > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_l]) > ((__int128)0)); /* d > 0 */
  __typeof__(S_posf_lit_plus(TAG(a_l), a_x)) r = S_posf_lit_plus(TAG(a_l), a_x);
  MP_CHECK(inv_pos(r), "posf_lit_plus: sonuc NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_ratio{s1,s2:int | s1 >= 1; s2 >= 1}(a: NzF(s1), b: NzF(s2)):<> NnF */
void g_posf_ratio(void) {
  float a_a = nondet_float();
  float a_b = nondet_float();
  MP_ASSUME_TYPE(inv_pos(a_a)); /* a: NzF(s1) */
  MP_ASSUME_TYPE(inv_pos(a_b)); /* b: NzF(s2) */
  __typeof__(S_posf_ratio(a_a, a_b)) r = S_posf_ratio(a_a, a_b);
  MP_CHECK(inv_nn(r), "posf_ratio: sonuc NnF (imzadan)");
  MP_END();
}

/* fun posf_aa_opt{s:int | s >= 1}(r: NzF(s), h: UnitF):<> NzF(1) */
void g_posf_aa_opt(void) {
  float a_r = nondet_float();
  float a_h = nondet_float();
  MP_ASSUME_TYPE(inv_pos(a_r)); /* r: NzF(s) */
  MP_ASSUME_TYPE(inv_unit(a_h)); /* h: UnitF */
  __typeof__(S_posf_aa_opt(a_r, a_h)) r = S_posf_aa_opt(a_r, a_h);
  MP_CHECK(inv_pos(r), "posf_aa_opt: sonuc NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_plus_half{s1,s2:int | s1 >= 1; s2 >= 1}(a: NzF(s1), m: NzF(s2)):<> @(float, NzF(1)) */
void g_posf_plus_half(void) {
  float a_a = nondet_float();
  float a_m = nondet_float();
  MP_ASSUME_TYPE(inv_pos(a_a)); /* a: NzF(s1) */
  MP_ASSUME_TYPE(inv_pos(a_m)); /* m: NzF(s2) */
  __typeof__(S_posf_plus_half(a_a, a_m)) r = S_posf_plus_half(a_a, a_m);
  MP_CHECK(inv_pos(r.atslab__1), "posf_plus_half: bilesen 1 NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_gt_test{n:nat}{d:pos}(x: float, k: FLit(n, d)):<> @(bool, NzF(1)) */
void g_posf_gt_test(void) {
  float a_x = nondet_float();
  unsigned a_k = nondet_uint();
  MP_ASSUME_TYPE(a_k < FLIT_COUNT); /* k: FLit(n, d) */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_k]) >= ((__int128)0)); /* n >= 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_k]) > ((__int128)0)); /* d > 0 */
  __typeof__(S_posf_gt_test(a_x, TAG(a_k))) r = S_posf_gt_test(a_x, TAG(a_k));
  MP_CHECK(inv_pos(r.atslab__1), "posf_gt_test: bilesen 1 NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_le_test{n:nat}{d:pos}(x: float, k: FLit(n, d)):<> @(bool, NzF(1)) */
void g_posf_le_test(void) {
  float a_x = nondet_float();
  unsigned a_k = nondet_uint();
  MP_ASSUME_TYPE(a_k < FLIT_COUNT); /* k: FLit(n, d) */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_k]) >= ((__int128)0)); /* n >= 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_k]) > ((__int128)0)); /* d > 0 */
  __typeof__(S_posf_le_test(a_x, TAG(a_k))) r = S_posf_le_test(a_x, TAG(a_k));
  MP_CHECK(inv_pos(r.atslab__1), "posf_le_test: bilesen 1 NzF(1) (imzadan)");
  MP_END();
}

/* fun posf_lt_test{n,d:pos}(x: float, k: FLit(n, d)):<> @(bool, NzF(1)) */
void g_posf_lt_test(void) {
  float a_x = nondet_float();
  unsigned a_k = nondet_uint();
  MP_ASSUME_TYPE(a_k < FLIT_COUNT); /* k: FLit(n, d) */
  MP_ASSUME_TYPE(((__int128)FLIT_NUM[a_k]) > ((__int128)0)); /* n > 0 */
  MP_ASSUME_TYPE(((__int128)FLIT_DEN[a_k]) > ((__int128)0)); /* d > 0 */
  __typeof__(S_posf_lt_test(a_x, TAG(a_k))) r = S_posf_lt_test(a_x, TAG(a_k));
  MP_CHECK(inv_pos(r.atslab__1), "posf_lt_test: bilesen 1 NzF(1) (imzadan)");
  MP_END();
}

/* fun nzf_eq0_test(x: float):<> @(bool, NzF(0)) */
void g_nzf_eq0_test(void) {
  float a_x = nondet_float();
  __typeof__(S_nzf_eq0_test(a_x)) r = S_nzf_eq0_test(a_x);
  MP_CHECK(inv_nz(r.atslab__1), "nzf_eq0_test: bilesen 1 NzF(0) (imzadan)");
  MP_END();
}

/* fun nzf_diff_test(x1: float, x0: float):<> @(bool, NzF(0)) */
void g_nzf_diff_test(void) {
  float a_x1 = nondet_float();
  float a_x0 = nondet_float();
  __typeof__(S_nzf_diff_test(a_x1, a_x0)) r = S_nzf_diff_test(a_x1, a_x0);
  MP_CHECK(inv_nz(r.atslab__1), "nzf_diff_test: bilesen 1 NzF(0) (imzadan)");
  MP_END();
}
