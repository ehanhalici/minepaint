/* tests/proofs/x11_axis_step.c: xi2_axis_sample'in maske okuyuculari, GENEL mask_len (1 .. 262140) icin adim lemmalari
   (x11_axis.c tek parca harness'i mask_len = 2'de bellek asimina gidiyordu). Uretilen C: win_x11/xi2_axis.dats yerel
   islevleri bit_set (tek bit okuma: bayt k / 8, bit k mod 8) ve count_set (biriktiricili kuyruk ozyineleme; patsopt bunu
   goto dongusune cevirir). Maske keyfi uzunlukta (simgesel boyutlu TEK nesne) ve keyfi icerikte.
   Tumevarim (el argumani; [SINIR] proofs.list x11.xi2_mask_*):
     (i)  p_xi2_mask_bit: her len, her k (k <= XI2_MASK_BITS_MAX), maske NULL ya da len bayt: bit_set sinir icinde okur
          (CBMC isaretci denetimi) ve sonuc == (k / 8 < len ve maske NULL degil ? maske[k / 8] bit (k mod 8) : 0); CopyOk.
     (ii) p_xi2_mask_count_step: count_set(k, rem = 1, acc) == acc + bit(k - 1) (govdenin tek adimi; kuyruk cagrisinin
          argumanlari: rem - 1, acc + bit(k - rem)). Govde her rem icin ayni koddur: count_set(k, r, c) =
          count_set(k, r - 1, c + bit(k - r)).
     (iii) p_xi2_mask_count_end: rem = 0 -> acc aynen, CopyOk aynen (bitis).
     Baslangic count_below(k) = count_set(k, k, 0, CopyOk) (xi2_axis.dats; tek satir). r uzerinde tumevarimla
     count_set(k, r, c) = c + sum_{i = k - r}^{k - 1} bit(i); r = k'da count_below(k) = [0, k) kurulu bit sayisi.
     Sayac tasmaz: c + r <= k <= XI2_MASK_BITS_MAX tipte (count_set imzasi).
     (iv) p_xi2_mask_value_at: deger dizisi NULL ya da nval double (X sozlesmesi: nval = maskedeki kurulu bit sayisi,
          count_below(8 len)), her idx: value_at sinir icinde okur, sonuc idx < nval ve dizi NULL degilse vals[idx], aksi
          0.0; CopyOk. axis_read_in bu dort parcayi zincirler (bit_set(axis); varsa idx = count_below(axis) < nval =
          count_below(8 len), cunku axis biti kurulu); axis_value'nun secim mantigi uzunluktan bagimsizdir ve
          x11.xi2_raw (mask_len = 1) uctan uca kanitlidir. */
#include "proof.h"
#include <X11/extensions/XInput2.h>

#include "win_x11_xi2_axis_dats.c"

#define MASK_LEN_LIMIT 262140 /* XI2_MASK_LEN_MAX (xi2_pure.sats) */
#define MASK_BITS_LIMIT (8 * MASK_LEN_LIMIT)

typedef __typeof__(L_win_x11_xi2_axis__bit_set(0, 0, 0)) bit_res;
typedef __typeof__(L_win_x11_xi2_axis__count_set(0, 0, 0, 0, 0, 0)) cnt_res;
typedef __typeof__(L_win_x11_xi2_axis__value_at(0, 0, 0)) val_res;

static XIRawEvent raw;
static int mlen;

static void setup_mask(void) {
  mlen = nondet_int();
  MP_ASSUME_TYPE(mlen >= 0 && mlen <= MASK_LEN_LIMIT); /* n <= XI2_MASK_LEN_MAX (tipte) */
  raw.valuators.mask_len = mlen;
  unsigned char *m = NULL;
  if (mlen > 0 && nondet_bool()) {
    m = malloc((size_t)mlen);
    __CPROVER_assume(m != NULL);
  }
  raw.valuators.mask = m; /* X sozlesmesi: NULL ya da mask_len bayt (ASSUMPTIONS X-VALUATOR) */
}
static int bit_of(int k) {
  const unsigned char *m = raw.valuators.mask;
  if (m == NULL || k / 8 >= mlen) return 0;
  return (m[k / 8] >> (k % 8)) & 1;
}

void p_xi2_mask_bit(void) {
  setup_mask();
  int k = nondet_int();
  MP_ASSUME_TYPE(k >= 0 && k <= MASK_BITS_LIMIT);
  bit_res r = L_win_x11_xi2_axis__bit_set(&raw, mlen, k);
  MP_CHECK((r.atslab__0 != 0) == (bit_of(k) != 0), "bit_set: maske[k / 8] bit k mod 8, aralik disi ya da NULL 0");
  MP_CHECK(r.atslab__1 == TAG(0), "bit_set: CopyOk");
  MP_END();
}

void p_xi2_mask_count_step(void) {
  setup_mask();
  int k = nondet_int(), acc = nondet_int();
  MP_ASSUME_TYPE(k >= 1 && k <= MASK_BITS_LIMIT && acc >= 0 && acc <= k - 1); /* c + r <= k, r = 1 */
  cnt_res r = L_win_x11_xi2_axis__count_set(&raw, mlen, k, 1, acc, TAG(0));
  MP_CHECK(r.atslab__0 == acc + bit_of(k - 1), "count_set tek adim: acc + bit(k - 1)");
  MP_CHECK(r.atslab__1 == TAG(0), "count_set: CopyOk birikir");
  MP_END();
}

void p_xi2_mask_count_end(void) {
  setup_mask();
  int k = nondet_int(), acc = nondet_int();
  MP_ASSUME_TYPE(k >= 0 && k <= MASK_BITS_LIMIT && acc >= 0 && acc <= k);
  cnt_res r = L_win_x11_xi2_axis__count_set(&raw, mlen, k, 0, acc, TAG(0));
  MP_CHECK(r.atslab__0 == acc && r.atslab__1 == TAG(0), "count_set rem = 0: acc ve CopyOk aynen");
  MP_END();
}

void p_xi2_mask_value_at(void) {
  int nval = nondet_int(), idx = nondet_int();
  MP_ASSUME_TYPE(nval >= 0 && nval <= MASK_BITS_LIMIT && idx >= 0 && idx <= MASK_BITS_LIMIT);
  double *vals = NULL;
  if (nval > 0 && nondet_bool()) {
    vals = malloc((size_t)nval * sizeof(double));
    __CPROVER_assume(vals != NULL);
  }
  val_res r = L_win_x11_xi2_axis__value_at(vals, idx, nval);
  double want = (vals != NULL && idx < nval) ? vals[idx] : 0.0;
  MP_CHECK(d_bits(r.atslab__0) == d_bits(want), "value_at: idx < nval ve dizi varsa vals[idx], aksi 0.0");
  MP_CHECK(r.atslab__1 == TAG(0), "value_at: CopyOk");
  MP_END();
}
