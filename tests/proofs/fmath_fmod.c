/* tests/proofs/fmath_fmod.c
   fm_fmodf KESINLIK ispati, lemmalara bolunmus (tek parca --unwind 301 kosusu 3000 sn'de bitmiyordu), patsopt'un
   URETTIGI C uzerinde (sys/fmath.dats yerel islevleri fmod_up / fmod_dn). Ozellik: sonlu x >= y > 0 icin
   r = fm_fmodf(x, y): 0 <= r < y ve x - r, y'nin tamsayi katidir (matematiksel olarak kesin x mod y).
   Tumevarim (el argumani; [SINIR] proofs.list fmath.fmod_*):
     Yukari evre (fmod_up, p_fmod_up_step): t_0 = y, t_{k+1} = t_k + t_k (kesin: tasma yok, t_k + t_k <= r <= 2^128),
       2 t_k <= x oldukca. x / y <= 2^128 / 2^-149 = 2^277 oldugundan en cok 277 adim (metrik siniri 300 ulasilmaz).
       Cikista t = y 2^j (kesin) ve x < 2 t.
     Asagi evre degismezi D(r, t, j): t = y 2^j (kesin), 0 <= r < 2 t, x - r = n y (n tamsayi), r double'da kesin.
       Baslangic: r = x, n = 0, x < 2 t. Adim (fmod_dn govdesi: r1 = r >= t ? r - t : r; j > 0 ise t * 0.5 ile yinele):
       p_fmod_dn_base (j = 0, tek cikarma) ve p_fmod_dn_step (j = 1: cikarma, yarilama, cikarma; yarilama kesin) her
       sonlu r, t icin: r1 = r - t TAM (t <= r < 2 t, Sterbenz) ya da r, 0 <= r1 < t; t / 2 tam. t = y 2^j, j >= 1
       iken t y'nin tamsayi katidir: x - r1 = (n + 2^j) y. Yinelemenin govdesi her j icin aynidir (kuyruk cagrisi:
       fmod_dn(r, t, j) = fmod_dn(step(r, t), t / 2, j - 1)): D tumevarimla korunur; j = 0'da sonuc 0 <= r < y.
     Float'a donus (el): r < y, r ayni zamanda x - n y oldugundan 2^min(ex, ey) izgarasinda
       (x >= y: ulp(x) >= ulp(y)), r = k 2^ey, k < My < 2^24: binary32'de kesin.
   p_fmod_special NaN/sonsuz/x < y kollarini denetler. Uctan uca kosum (bagimsiz tamsayi modeliyle esitlik) us farki
   <= 6 ile bile 3000 sn'de bitmedi; zincir yukaridaki el tumevarimidir.
   proofs.list satirlari: fmath.fmod_up_step, fmath.fmod_dn_base, fmath.fmod_dn_step, fmath.fmod_special. */
#include "proof.h"
#include "wide.h"
#include "sys_fmath_dats.c"

typedef __typeof__(L_sys_fmath__fmod_up(0.0, 0.0, 0)) up_res;

/* pozitif sonlu (ya da +0) double, y 2^-149 .. 2^128 araliginda t */
static int d_in(double t) { return t >= 1.401298464324817e-45 && t <= 3.402823669209385e38; }

/* r - t TAM mi: s 2^? == r - t (r >= t > 0, r < 2 t: us farki <= 1) */
static int exact_sub(double r, double t, double s) {
  u128 R, T, S; int er, et, es;
  ddec(r, &R, &er); ddec(t, &T, &et);
  int m = er < et ? er : et;
  u128 D = (R << (er - m)) - (T << (et - m));
  if (s == 0.0) return D == 0;
  ddec(s, &S, &es);
  return cmp_pow(S, es, D, m) == 0;
}

void p_fmod_up_step(void) {
  double r = nondet_double(), t = nondet_double();
  MP_ASSUME_TYPE(d_in(t) && r >= t && r <= 3.402823669209385e38);
  up_res u = L_sys_fmath__fmod_up(r, t, 299);
  if (t + t <= r) {
    MP_CHECK(u.atslab__1 == 300 && d_bits(u.atslab__0) == d_bits(t * 2.0), "2 t <= r: tek ikileme (j 300'de durur)");
    MP_CHECK(u.atslab__0 / 2.0 == t && u.atslab__0 <= r, "ikileme kesin, tasma yok");
  } else {
    MP_CHECK(u.atslab__1 == 299 && d_bits(u.atslab__0) == d_bits(t), "2 t > r: dur, t aynen");
  }
  MP_END();
}

void p_fmod_dn_base(void) {
  double r = nondet_double(), t = nondet_double();
  MP_ASSUME_TYPE(d_in(t) && r >= 0.0 && r < t + t);
  double s = L_sys_fmath__fmod_dn(r, t, 0);
  if (r >= t)
    MP_CHECK(exact_sub(r, t, s), "t <= r < 2 t: r - t tam (Sterbenz)");
  else
    MP_CHECK(d_bits(s) == d_bits(r), "r < t: r aynen");
  MP_CHECK(s >= 0.0 && s < t, "0 <= sonuc < t");
  MP_END();
}

void p_fmod_dn_step(void) {
  double r = nondet_double(), t = nondet_double();
  MP_ASSUME_TYPE(d_in(t) && t >= 2.802596928649634e-45 && r >= 0.0 && r < t + t);
  double s = L_sys_fmath__fmod_dn(r, t, 1);
  double r1 = r >= t ? r - t : r, h = t * 0.5;
  MP_CHECK(r < t || exact_sub(r, t, r1), "ilk cikarma tam");
  MP_CHECK(h + h == t && d_in(h), "t / 2 tam (alttan tasma yok)");
  MP_CHECK(r1 >= 0.0 && r1 < t, "ara degismez 0 <= r1 < 2 (t / 2)");
  if (r1 >= h)
    MP_CHECK(exact_sub(r1, h, s), "ikinci cikarma tam");
  else
    MP_CHECK(d_bits(s) == d_bits(r1), "r1 < t / 2: aynen");
  MP_CHECK(s >= 0.0 && s < h, "0 <= sonuc < t / 2");
  MP_END();
}

void p_fmod_special(void) {
  float x = nondet_float(), y = nondet_float();
  MP_ASSUME_TYPE(x != x || x >= 0.0f);
  MP_ASSUME_TYPE(y != y || y > 0.0f);
  MP_ASSUME_TYPE(x != x || y != y || x > 3.40282347e38f || y > 3.40282347e38f || x < y);
  float r = S_fm_fmodf(x, y);
  if (x != x || y != y || x > 3.40282347e38f)
    MP_CHECK(r != r, "NaN girdi ya da x = +inf -> NaN");
  else
    MP_CHECK(f_bits(r) == f_bits(x), "y = +inf ya da x < y -> x (bit bit, -0 korunur)");
  MP_END();
}
