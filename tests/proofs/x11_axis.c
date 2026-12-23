/* tests/proofs/x11_axis.c: win_x11/xi2_axis.dats xi2_axis_sample (ham XI2 olayinda valuator ekseni okuma), patsopt'un URETTIGI C
   uzerinde (win_x11_xi2_axis_dats.c; win_x11/xlib_copy.dats ve win_x11/xi2_pure.dats ayri birimler). Eski xi2_raw.cats okuyuculari
   (xi2_raw_mask_byte / xi2_raw_value_at ...) artik ATS: maske baytlari ve deger dizisi yalniz xcopy_uchar_at /
   xcopy_double_at ile (memcpy; CBMC'nin sinir denetimli modeli) kopyalanir, indeks tipte i < n'dir.
   GUVENILEN TABAN (tek X sunucusu sozlesmesi satiri): XIRawEvent.valuators.mask `mask_len` bayt tasir ve `values` /
   `raw_values` dizileri maskedeki kurulu bit sayisi (popcount) kadar double tasir ya da NULL'dur. Olay icerigi (maske
   baytlari, double degerleri) keyfi bit desenidir (NaN, +-inf, +-0 dahil). Beklenen sonuc bagimsiz bir C zinciriyle
   hesaplanir. */
#include "proof.h"
#include <X11/extensions/XInput2.h>

#include "win_x11_xi2_axis_dats.c"

#ifndef MASK_LEN
#define MASK_LEN (-1) /* -1: aralik disi uzunluk kolu (maske tek bayt, hicbir bayt okunmamali); >= 0: tam bu uzunluk */
#endif
#define MASK_MAX (MASK_LEN > 0 ? MASK_LEN : 0)
#define MASK_LEN_LIMIT 262140 /* XI2_MASK_LEN_MAX (xi2_pure.sats) */
enum { S_PRESENT, S_ABSENT, S_REJECTED }; /* AxisSample kurucu sirasi */

static int popcount_bytes(const unsigned char *m, int len) {
  int c = 0;
  for (int i = 0; i < MASK_MAX; i++) {
    if (i >= len) break;
    for (int b = 0; b < 8; b++) c += (m[i] >> b) & 1;
  }
  return c;
}
/* [0, k) araligindaki kurulu bit sayisi */
static int count_below_k(const unsigned char *m, int len, int k) {
  int c = 0;
  for (int i = 0; i < MASK_MAX; i++) {
    if (i >= len) break;
    for (int b = 0; b < 8; b++)
      if (8 * i + b < k) c += (m[i] >> b) & 1;
  }
  return c;
}
/* tam nv double'lik nesne (nv <= 8 * MASK_MAX): simgesel boyutlu nesne CBMC'yi bogar, bu yuzden sabit boyutlu nesneler arasinda secilir */
#define DCASE(k) case k: p = malloc((k) * sizeof(double)); break;
static double *alloc_vals(int nv) {
  double *p = NULL;
  switch (nv) {
  case 0: p = malloc(sizeof(double)); break; /* hic deger okunmaz */
  DCASE(1) DCASE(2) DCASE(3) DCASE(4) DCASE(5) DCASE(6) DCASE(7) DCASE(8)
#if MASK_LEN >= 2
  DCASE(9) DCASE(10) DCASE(11) DCASE(12) DCASE(13) DCASE(14) DCASE(15) DCASE(16)
#endif
  default: __CPROVER_assume(0);
  }
  __CPROVER_assume(p != NULL);
  return p;
}

void p_xi2_raw(void) {
  XIRawEvent raw;
  int len = MASK_LEN >= 0 ? MASK_LEN : nondet_int();
  if (MASK_LEN < 0) MP_ASSUME_EXTERNAL(len < 0 || len > MASK_LEN_LIMIT);
  int modeled = MASK_LEN >= 0;
  raw.valuators.mask_len = len;
  raw.valuators.mask = nondet_bool() ? NULL : malloc(modeled && len > 0 ? (size_t)len : 1);
  int L = raw.valuators.mask ? (modeled ? len : 0) : 0;
  int nv = (raw.valuators.mask && modeled) ? popcount_bytes(raw.valuators.mask, len) : 0;
  /* X sunucusu sozlesmesi (TEK guvenilen satir): values ve raw_values, maskedeki kurulu bit sayisi kadar double tasir. */
  raw.valuators.values = nondet_bool() ? NULL : alloc_vals(nv);
  raw.raw_values = nondet_bool() ? NULL : alloc_vals(nv);
  int axis = nondet_int();
  MP_ASSUME_TYPE(axis >= 0 && axis <= 65535); /* xi2_axis_sample{a:nat | a <= XI2_CARD16_MAX} */

  __typeof__(xi2_axis_sample(&raw, axis)) r = xi2_axis_sample(&raw, axis);

  int expect_sample, present = 0;
  double expect_v = 0.0;
  if (raw.valuators.mask && !modeled) {
    expect_sample = S_REJECTED; /* uzunluk dis veri araliginin disinda: bozuk olay reddedilir, hicbir bayt okunmaz */
  } else {
    if (L > 0 && axis < 8 * L) present = (raw.valuators.mask[axis / 8] >> (axis % 8)) & 1;
    expect_sample = present ? S_PRESENT : S_ABSENT;
    if (present) {
      int idx = count_below_k(raw.valuators.mask, L, axis);
      int nval = popcount_bytes(raw.valuators.mask, L);
      MP_CHECK(idx < nval && nval == nv, "kehanet: deger indeksi popcount icinde");
      int has_v = raw.valuators.values != NULL, has_r = raw.raw_values != NULL;
      double v = has_v ? raw.valuators.values[idx] : 0.0;
      double rv = has_r ? raw.raw_values[idx] : 0.0;
      if (v > 0.0) expect_v = v;
      else if (rv > 0.0) expect_v = rv;
      else if (has_v) expect_v = v;
      else if (has_r) expect_v = rv;
      else expect_v = 0.0;
    }
  }
  MP_CHECK(r.atslab__0 == TAG(expect_sample), "ornek turu: eksen maskede mi, uzunluk araliginda mi");
  MP_CHECK(d_bits(r.atslab__1) == d_bits(expect_v), "deger: values[idx] > 0, yoksa raw_values[idx] > 0, yoksa mevcut dizinin degeri, yoksa 0.0");
  MP_CHECK(r.atslab__2 == TAG(0), "tum xcopy_* kopyalari hedefi dondurdu (CopyOk)");
  MP_END();
}
