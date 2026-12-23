/* tests/proofs/wl_wire.c: Wayland tel bicimi (win_wl/wire_pure.dats), patsopt'un URETTIGI C uzerinde. Kehanet: telin tanimi (32 bit little-endian sozcuk; ikinci sozcuk boy << 16 | islem) burada
   bagimsiz bir C okuyucusuyla yazilir. Tampon icerigi ve yerler belirlenimsizdir. */
#include "proof.h"
#include "win_wl_wire_pure_dats.c"

#define IN_CAP 65536
#define OUT_CAP 8192

int nondet_int(void);

static uint32_t rd(const unsigned char *b, int i) {
  return (uint32_t)b[i] | (uint32_t)b[i + 1] << 8 | (uint32_t)b[i + 2] << 16 | (uint32_t)b[i + 3] << 24;
}

/* Isaretli <-> isaretsiz sozcuk: iki yon de ozdeslik, deger 2^32 tabaninda ayni. */
void p_wl_word_int(void) {
  int i = nondet_int();
  unsigned w = nondet_uint();
  MP_CHECK(wl_word_of_int(i) == (uint32_t)i, "word_of_int: ikiye tumleyen");
  MP_CHECK(wl_int_of_word(wl_word_of_int(i)) == i, "int_of_word (word_of_int i) = i, her i");
  MP_CHECK(wl_word_of_int(wl_int_of_word(w)) == w, "word_of_int (int_of_word w) = w, her w");
  MP_END();
}

/* Yaz -> oku = ozdeslik; baska bayt degismez. */
void p_wl_word(void) {
  unsigned char b[OUT_CAP];
  int i = nondet_int(), k = nondet_int();
  unsigned w = nondet_uint();
  MP_ASSUME_TYPE(i >= 0 && i <= OUT_CAP - 4);
  MP_ASSUME_TYPE(k >= 0 && k < OUT_CAP && (k < i || k >= i + 4));
  unsigned char old = b[k];
  wl_wire_put(b, i, w);
  MP_CHECK(rd(b, i) == w, "wire_put: little-endian sozcuk");
  MP_CHECK(wl_wire_word(b, i) == w, "wire_word (wire_put w) = w");
  MP_CHECK(b[k] == old, "wire_put yalniz 4 bayt yazar");
  MP_END();
}

/* Baslik cozumu: her bayt dizisi ve her [s, e). */
void p_wl_msg_head(void) {
  unsigned char b[IN_CAP];
  int s = nondet_int(), e = nondet_int();
  MP_ASSUME_TYPE(0 <= s && s <= e && e <= IN_CAP);
  __typeof__(wl_msg_head(b, s, e)) r = wl_msg_head(b, s, e);
  int st;
  if (e - s < 8) {
    st = 0;
  } else {
    unsigned h = rd(b, s + 4), size = h >> 16;
    st = (size < 8 || size % 4 != 0) ? 1 : (int)size > e - s ? 0 : 2;
    if (st == 2)
      MP_CHECK(r.atslab__obj == rd(b, s) && r.atslab__opc == (int)(h & 0xffff) && r.atslab__size == (int)size,
               "tam mesaj: nesne, islem ve boy telden");
  }
  MP_CHECK(r.atslab__st == st, "durum: 0 eksik, 1 bozuk boy, 2 tam");
  if (r.atslab__st == 2) MP_CHECK(r.atslab__size >= 8 && r.atslab__size % 4 == 0 && s + r.atslab__size <= e, "tam mesaj [s, e) icinde");
  MP_END();
}

/* Dizge/dizi argumaninin yeri. */
void p_wl_arg_span(void) {
  unsigned char b[IN_CAP];
  int i = nondet_int(), e = nondet_int();
  MP_ASSUME_TYPE(0 <= i && i <= IN_CAP - 4 && i + 4 <= e && e <= IN_CAP);
  __typeof__(wl_arg_span(b, i, e)) r = wl_arg_span(b, i, e);
  uint64_t len = rd(b, i), next = (uint64_t)i + 4 + (len + 3) / 4 * 4;
  _Bool ok = next <= (uint64_t)e;
  MP_CHECK((r.atslab__ok != 0) == ok, "ok <-> uzunluk + dolgu mesaja sigar");
  if (ok) MP_CHECK((uint64_t)r.atslab__len == len && (uint64_t)r.atslab__next == next, "len ve sonraki arguman");
  else MP_CHECK(r.atslab__next == e, "sigmayan dizge: okunmaz");
  MP_END();
}

/* bytes_compact: [s, e) basa kayar, sira korunur (adim lemmasi: shift_down tek adim; tumevarim n uzerinde).
   SINIR: uctan uca en cok 8 bayt; her uzunluk icin shift_down'in degismezi (j <= i, hedef kaynagin gerisinde) tiptedir. */
void p_wl_compact(void) {
  unsigned char b[IN_CAP];
  int s = nondet_int(), e = nondet_int(), k = nondet_int();
  MP_ASSUME_TYPE(0 <= s && s <= e && e <= IN_CAP);
  __CPROVER_assume(e - s <= 8); /* SINIR */
  MP_ASSUME_TYPE(0 <= k && k < e - s);
  unsigned char w = b[s + k]; /* keyfi k: tek tanik butun baytlari kapsar */
  int n = wl_bytes_compact(b, s, e);
  MP_CHECK(n == e - s && b[k] == w, "k'inci islenmemis bayt basta k'inci bayttir");
  MP_END();
}

/* bytes_are: teldeki dizge = ATS dizgesi (NUL ve boy dahil). */
void p_wl_bytes_are(void) {
  unsigned char b[IN_CAP];
  char s[41];
  int i = nondet_int(), len = nondet_int(), n = nondet_int();
  MP_ASSUME_TYPE(i >= 0 && i <= IN_CAP && len >= 0 && len <= IN_CAP - i && n >= 0 && n <= 40);
  for (int j = 0; j < 41; j++) MP_ASSUME_TYPE(j < n ? s[j] != 0 : j > n || s[j] == 0);
  _Bool eq = len == n + 1;
  for (int j = 0; j < 41; j++)
    if (eq && j <= n && b[i + j] != (unsigned char)s[j]) eq = 0;
  MP_CHECK((wl_bytes_are(b, i, len, s) != 0) == eq, "bytes_are <-> boy n + 1 ve butun baytlar ayni");
  MP_END();
}
