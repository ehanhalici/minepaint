/* tests/proofs/wl_link.c: baglanti kabugunun saf kararlari (win_wl/link_pure.dats), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include "win_wl_link_pure_dats.c"

/* Bekleme butcesi: gercek adimdan yola cikan butun (idle, busy) ciftleri. */
void p_wl_budget(void) {
  R_win_wl_link_pure__idle__busy b;
  MP_ASSUME_TYPE(0 <= b.atslab__idle && b.atslab__idle <= 50 && 0 <= b.atslab__busy && b.atslab__busy <= 100000);
  int i = b.atslab__idle, n = b.atslab__busy;
  _Bool moved = nondet_bool();
  MP_CHECK((wl_budget_left(b) != 0) == (i + n > 0), "butce kaldi mi");
  if (i + n > 0) {
    R_win_wl_link_pure__idle__busy t = wl_budget_spend(b, moved);
    int i2 = t.atslab__idle, n2 = t.atslab__busy;
    MP_CHECK(0 <= i2 && 0 <= n2 && i2 + n2 < i + n, "her tur harcar");
    if (moved && n > 0) MP_CHECK(i2 == i && n2 == n - 1, "bayt gelen tur sessizlik butcesinden dusmez");
    if (!moved && i > 0) MP_CHECK(i2 == i - 1 && n2 == n, "sessiz tur yalniz sessizlik butcesinden duser");
    if ((moved && n == 0) || (!moved && i == 0)) MP_CHECK(i2 == 0 && n2 == 0, "biri bitince beklenmez");
  }
  MP_END();
}

/* Boylar, sinirlar, nesne adi ve imlec pikselinin yeri. */
void p_wl_link_nums(void) {
  unsigned w = nondet_uint();
  MP_CHECK(wl_keymap_len(w) == (w <= 1048576u ? (int)w : 0), "harita boyu: butun 2^32 deger");
  MP_CHECK(wl_table_len(w) == (w <= 65536u ? (int)w : 65536), "bicim tablosundan okunan boy: butun 2^32 deger");
  int z = nondet_int(), rc = nondet_int();
  long size = nondet_long();
  MP_CHECK((wl_size_holds(rc, size, z) != 0) == (rc == 0 && (long)z <= size), "olcum basarili ve dosyada en az z bayt var: butun degerler");
  MP_CHECK((wl_call_ok(rc) != 0) == (rc == 0), "yalniz 0 donen cagri basarilidir");
  int n = nondet_int(), e = wl_extent_of(n);
  MP_CHECK(0 <= e && e <= 65535 && (n < 0 || n > 65535 || e == n), "pencere boyu aralikta; gecerli deger aynen");
  int p = nondet_int(), k = nondet_int(), j = nondet_int();
  MP_ASSUME_TYPE(0 <= k && k < 4 && 0 <= j && j < 4);
  int a = wl_name_tag(p, k), b = wl_name_tag(p, j);
  MP_CHECK(0 <= a && a <= 33554432 && (k == j || a != b), "nesne adi: araliginda, denemeler farkli");
  int q = nondet_int();
  __CPROVER_assume(0 <= p && p <= 4194304 && 0 <= q && q <= 4194304);
  MP_CHECK(p == q || wl_name_tag(p, k) != wl_name_tag(q, j), "farkli sureclerin adlari cakismaz");
  int c = nondet_int(), x = nondet_int(), y = nondet_int(), x2 = nondet_int(), y2 = nondet_int();
  MP_ASSUME_TYPE(24 <= c && c <= 72 && 0 <= x && x < c && 0 <= y && y < c && 0 <= x2 && x2 < c && 0 <= y2 && y2 < c);
  int o = wl_cursor_at(c, x, y), o2 = wl_cursor_at(c, x2, y2);
  MP_CHECK(o == 4 * (y * c + x) && 0 <= o && o + 4 <= 20736, "imlec pikseli havuzun icinde, satir adimi 4 c");
  MP_CHECK((x == x2 && y == y2) || o + 4 <= o2 || o2 + 4 <= o, "iki piksel ust uste binmez");
  MP_END();
}
