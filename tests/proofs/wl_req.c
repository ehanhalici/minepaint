/* tests/proofs/wl_req.c: isteklerin kodlanmasi (win_wl/req_pure.dats + wire_pure.dats), patsopt'un URETTIGI C uzerinde. Kehanet
   telin tanimidir (rd); cozucunun ayni tanimi okudugu wl.msg_head ve wl.word'dadir: kodla -> coz = ozdeslik. */
#include "proof.h"
#include "win_wl_req_pure_dats.c"

#define OUT_CAP 8192

static uint32_t rd(const unsigned char *b, int i) {
  return (uint32_t)b[i] | (uint32_t)b[i + 1] << 8 | (uint32_t)b[i + 2] << 16 | (uint32_t)b[i + 3] << 24;
}

#ifdef PUTN
/* putN: baslik + N sozcuk. scripts/check_wayland.py W002 her istegin govdesinin putN(o, m, self.id, islem, argumanlar
   XML sirasinda) oldugunu zorlar; bu lemma o govdenin telde tam o mesaji yazdigini kanitlar. */
#define GLUE_(a, b) a##b
#define GLUE(a, b) GLUE_(a, b)
#define PUT GLUE(L_win_wl_req_pure__put, PUTN)
void p_wl_put(void) {
  unsigned char o[OUT_CAP];
  int m = nondet_int(), opc = nondet_int(), k = nondet_int();
  unsigned id = nondet_uint(), a[7];
  const int size = 8 + 4 * PUTN;
  MP_ASSUME_TYPE(m >= 0 && m <= OUT_CAP - size);
  MP_ASSUME_TYPE(opc >= 0 && opc < 65536);
  MP_ASSUME_TYPE(k >= 0 && k < OUT_CAP && (k < m || k >= m + size));
  unsigned char old = o[k];
#if PUTN == 0
  int r = PUT(o, m, id, opc);
#elif PUTN == 1
  int r = PUT(o, m, id, opc, a[0]);
#elif PUTN == 2
  int r = PUT(o, m, id, opc, a[0], a[1]);
#elif PUTN == 3
  int r = PUT(o, m, id, opc, a[0], a[1], a[2]);
#elif PUTN == 4
  int r = PUT(o, m, id, opc, a[0], a[1], a[2], a[3]);
#elif PUTN == 6
  int r = PUT(o, m, id, opc, a[0], a[1], a[2], a[3], a[4], a[5]);
#endif
  MP_CHECK(r == m + size, "donus = m + boy");
  MP_CHECK(rd(o, m) == id && rd(o, m + 4) == ((uint32_t)size << 16 | (uint32_t)opc), "baslik: nesne, boy << 16 | islem");
  for (int i = 0; i < PUTN; i++) MP_CHECK(rd(o, m + 8 + 4 * i) == a[i], "i'inci arguman yerinde");
  MP_CHECK(o[k] == old, "mesajin disina yazilmaz");
  MP_END();
}
#endif

/* Dizge baytlari, tumevarim adimi: put_chars(i, k) once b[i] = s[k] (dizge bittiyse 0) yazar, sonra (i + 1, k + 1) ya da
   (i + 1, k) ile kendini cagirir. rem = e - i <= 2 icin her k ve her dizge (<= 40): iki adimin zinciri; genel uzunluk
   tumevarimla (olcu e - i, tipte). */
void p_wl_chars(void) {
  unsigned char o[8];
  char s[41];
  int k = nondet_int(), n = nondet_int(), rem = nondet_int();
  MP_ASSUME_TYPE(0 <= n && n <= 40 && 0 <= k && k <= n && 0 <= rem && rem <= 2);
  MP_ASSUME_TYPE(s[n] == 0);
  if (k < n) MP_ASSUME_TYPE(s[k] != 0);
  if (k + 1 < n) MP_ASSUME_TYPE(s[k + 1] != 0);
  unsigned char old = o[3 + rem];
  L_win_wl_req_pure__put_chars(o, 3, 3 + rem, s, k);
  if (rem >= 1) MP_CHECK(o[3] == (k < n ? (unsigned char)s[k] : 0), "ilk bayt: dizge ya da dolgu");
  if (rem >= 2) MP_CHECK(o[4] == (k + 1 < n ? (unsigned char)s[k + 1] : 0), "ikinci bayt: siradaki karakter ya da dolgu");
  MP_CHECK(o[3 + rem] == old, "e'nin otesine yazilmaz");
  MP_END();
}

/* wl_registry.bind uctan uca. SINIR: ad <= 7 karakter, m = 8 (uzun ad: wl.chars tumevarimi). */
void p_wl_bind(void) {
  unsigned char o[64];
  char s[8];
  int m = 8, n = nondet_int(), k = nondet_int();
  unsigned name = nondet_uint(), ver = nondet_uint();
  R_win_wl_req_pure__iface__id self, id;
  MP_ASSUME_TYPE(n >= 0 && n <= 7);
  for (int i = 0; i < 8; i++) MP_ASSUME_TYPE(i < n ? s[i] != 0 : i > n || s[i] == 0);
  int r = mp_wl_registry_bind(o, m, self, name, s, ver, id);
  int pad = (n + 4) / 4 * 4;
  MP_CHECK(r == m + 24 + pad, "boy = 8 + ad + dizge + surum + numara");
  MP_CHECK(rd(o, m) == self.atslab__id && rd(o, m + 4) == (uint32_t)(r - m) << 16, "baslik: islem 0");
  MP_CHECK(rd(o, m + 8) == name && rd(o, m + 12) == (uint32_t)n + 1, "ad ve dizge boyu (NUL dahil)");
  MP_ASSUME_TYPE(k >= 0 && k < pad);
  MP_CHECK(o[m + 16 + k] == (k < n ? (unsigned char)s[k] : 0), "dizge baytlari, NUL ve sifir dolgu");
  MP_CHECK(rd(o, r - 8) == ver && rd(o, r - 4) == id.atslab__id, "surum ve yeni numara");
  MP_END();
}
