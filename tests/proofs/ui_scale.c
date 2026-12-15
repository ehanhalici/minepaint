/* tests/proofs/ui_scale.c: HiDPI olcegi (Dilim 3), patsopt'un URETTIGI C uzerinde.
   (1) ui/ui_scale.dats ui_scale_parse: `Xft.dpi` ayristiricisi. Girdi: n = SCALE_N baytlik Text(n) tamponu,
       her bayt belirlenimsiz (tum bit desenleri), yalniz Text degismezi varsayilir: son bayt NUL (text_seal). Ozellik:
       UB yok (varsayilan denetimler), q in [4, 12], karar ScaleAccepted/ScaleMissing/ScaleOutOfRange'den biri ve
       asagidaki BAGIMSIZ tanimla (spec_parse) ayni karar ve ayni q (kabulde q = round(dpi / 24) yarim yukari, retde 4).
   (2) ui_dock_px: her q icin 250 * q / 4.
   (3) window/step_pure.dats fiziksel -> mantiksal donusumler (app_scale_log_*): her q in [4, 12] ve tipin tum
       araligi icin sonuc = v * 4 / q (sifira dogru kesme), |sonuc| <= |v|, isaret korunur, taban ozelligi
       r * q <= 4|v| < (r + 1) * q; kayan kenar (app_scale_log_xf) = (float)(4x) / (float)q tek yuvarlama ve
       q / 4 ile geri carpim (glScalef) fiziksel x'in en cok bir ulp komsusu (kesin esitlik CBMC karsi ornegiyle
       GECERSIZ: iki yuvarlama). */
#include "proof.h"
#include "ui_ui_scale_dats.c"

#ifndef SCALE_N
#define SCALE_N 20
#endif

typedef __typeof__(ui_scale_parse(0, 2)) SR;

/* Bagimsiz tanim. s = tamponun ilk NUL'una kadarki baytlar; son bayt (n - 1) her zaman NUL sayilir. Satirlar '\n'
   ile ayrilir; `Xft.dpi:` ile baslayan ILK satir karar verir (yoksa eksik). Deger: [ \t]* rakam+ ['.' rakam+] [ \t]*
   ve satir sonu: s icinde '\n' ya da s'nin sonu YALNIZ s'nin sonu son bayttan once ise (tampon kesik degil).
   Tamsayi kismi d (1000 ve ustu "buyuk"): q = (d + 12) / 24, 4 <= q <= 12 kabul, degilse aralik disi.
   Donus: 0 kabul, 1 eksik, 2 aralik disi; *q kabulde q. */
static int is_dig(unsigned char c) { return c >= '0' && c <= '9'; }
static int is_bl(unsigned char c) { return c == ' ' || c == '\t'; }
static int spec_parse(const unsigned char *b, int n, int *qout) {
  static const char P[8] = {'X', 'f', 't', '.', 'd', 'p', 'i', ':'};
  int len = 0, start = 0, k, i, match = 0, d = 0, nd = 0, nf = 0;
  while (len < n - 1 && b[len] != 0) len++; /* s = b[0 .. len) */
  /* 1. ilk `Xft.dpi:` satiri (satir baslari: 0 ve s icindeki her '\n'den sonrasi) */
  for (;;) {
    match = start + 8 <= len;
    for (k = 0; k < 8 && match; k++) match = b[start + k] == (unsigned char)P[k];
    if (match) break;
    i = start;
    while (i < len && b[i] != '\n') i++;
    if (i >= len) return 1; /* satir s'nin sonunda bitti: baska satir yok */
    start = i + 1;
  }
  /* 2. deger */
  i = start + 8;
  while (i < len && is_bl(b[i])) i++;
  while (i < len && is_dig(b[i])) { if (d < 1000) d = d * 10 + (b[i] - '0'); nd++; i++; }
  if (nd == 0) return 1;
  if (i < len && b[i] == '.') {
    i++;
    while (i < len && is_dig(b[i])) { nf++; i++; }
    if (nf == 0) return 1;
  }
  while (i < len && is_bl(b[i])) i++;
  if (i < len ? b[i] != '\n' : len >= n - 1) return 1;
  /* 3. q = round(d / 24) yarim yukari; d >= 1000 her durumda aralik disi */
  if (d >= 84 && d <= 299) { *qout = (d + 12) / 24; return 0; }
  return 2;
}

/* n = SCALE_N sabit (manifest her satirda bir n verir). Belirlenimsiz n (malloc(n)) ve n'de dogrusal olmayan tum
   bayt desenleri CBMC'yi n = 8'de bellek asimina goturur (olculdu); sabit n'de kisa dizgeler tamponun herhangi bir
   yerindeki NUL ile, kesik tampon (s'nin son bayta dek dolu oldugu) durum son bayttaki NUL ile kapsanir (bayt
   degerleri belirlenimsiz). */
void p_scale_parse(void) {
  const int n = SCALE_N;
  unsigned char b[SCALE_N];
  int i, q = 0, v;
  for (i = 0; i < n; i++) b[i] = nondet_uchar();
  MP_ASSUME_TYPE(b[n - 1] == 0); /* Text(n): son bayt NUL (text_seal) */
  SR r = ui_scale_parse(b, n);
  MP_CHECK(r.atslab__q >= 4 && r.atslab__q <= 12, "q in [4, 12] (ScaleQ)");
  MP_CHECK(r.atslab__verdict == TAG(0) || r.atslab__verdict == TAG(1) || r.atslab__verdict == TAG(2),
           "karar uc kurucudan biri");
  v = spec_parse(b, n, &q);
  MP_CHECK(r.atslab__verdict == TAG(v), "karar = bagimsiz tanim");
  MP_CHECK(v == 0 ? r.atslab__q == q : r.atslab__q == 4, "kabulde q = (d + 12) / 24, retde 4");
  MP_END();
}

/* Tam sayi d >= 0 icin q = (d + 12) / 24 = round(d / 24) yarim yukari = round(d * 4 / 96); kesirli dpi'de (d + f,
   0 <= f < 1) yuvarlama siniri 24 k + 12 tamsayi oldugundan sonuc ayni. Tum d in [0, 10000] icin tamsayi ozdesligi. */
void p_scale_round(void) {
  long d = nondet_long();
  MP_ASSUME_TYPE(d >= 0 && d <= 10000);
  long q = (d + 12) / 24;
  MP_CHECK(24 * q - 12 <= d && d < 24 * q + 12, "q = round(d / 24) yarim yukari: |d - 24 q| <= 12, ust sinir acik");
  MP_CHECK((q >= 4 && q <= 12) == (d >= 84 && d <= 299), "kabul <-> 84 <= d <= 299");
  MP_END();
}

void p_dock_px(void) {
  int q = nondet_int();
  MP_ASSUME_TYPE(q >= 4 && q <= 12);
  int w = ui_dock_px(q);
  MP_CHECK(w == 250 * q / 4, "ui_dock_px = DOCK_W * q / 4");
  MP_CHECK(w >= 250 && w <= 750, "ui_dock_px in [DOCK_W, 3 DOCK_W]");
  MP_END();
}

/* --- window/step_pure.dats donusumleri (ext adlari) --- */
extern int app_scale_log_pos(int x, int q);
extern int app_scale_log_local(int x, int q);
extern int app_scale_log_extent(int e, int q);
extern int app_scale_cover_extent(int e, int q);
extern float app_scale_log_xf(int x, int q);

static void conv_props(long x, int q, int r) {
  long a = x >= 0 ? x : -x, ra = r >= 0 ? r : -r;
  MP_CHECK(r == (x >= 0 ? (int)(x * 4 / q) : -(int)((-x) * 4 / q)), "donusum = v * 4 / q (sifira dogru)");
  MP_CHECK(ra <= a, "|sonuc| <= |v|");
  MP_CHECK(x >= 0 ? r >= 0 : r <= 0, "isaret korunur");
  MP_CHECK(ra * q <= 4 * a && 4 * a < (ra + 1) * q, "taban: |r| q <= 4|v| < (|r| + 1) q");
}

void p_scale_log_pos(void) {
  int x = nondet_int(), q = nondet_int();
  MP_ASSUME_TYPE(x >= -65535 && x <= 65535); /* ScreenPos */
  MP_ASSUME_TYPE(q >= 4 && q <= 12);         /* ScaleQ */
  conv_props(x, q, app_scale_log_pos(x, q));
  MP_END();
}

void p_scale_log_local(void) {
  int x = nondet_int(), q = nondet_int();
  MP_ASSUME_TYPE(x >= -131070 && x <= 131070); /* LocalPx */
  MP_ASSUME_TYPE(q >= 4 && q <= 12);
  conv_props(x, q, app_scale_log_local(x, q));
  MP_END();
}

void p_scale_log_extent(void) {
  int e = nondet_int(), q = nondet_int();
  MP_ASSUME_TYPE(e >= 0 && e <= 65535); /* ScreenExtent */
  MP_ASSUME_TYPE(q >= 4 && q <= 12);
  conv_props(e, q, app_scale_log_extent(e, q));
  MP_END();
}

/* F6: pencere boyutu tavanla: sonuc ceil(e * 4 / q), ScreenExtent icinde (<= e) ve olceklenince fiziksel boyutu
   orter (r * q >= 4 e), bir mantiksal pikselden fazla asmaz ((r - 1) * q < 4 e). */
void p_scale_cover_extent(void) {
  int e = nondet_int(), q = nondet_int();
  MP_ASSUME_TYPE(e >= 0 && e <= 65535); /* ScreenExtent */
  MP_ASSUME_TYPE(q >= 4 && q <= 12);
  int r = app_scale_cover_extent(e, q);
  MP_CHECK(r == (e * 4 + q - 1) / q, "tavan = (4 e + q - 1) / q");
  MP_CHECK(r >= 0 && r <= e, "sonuc ScreenExtent, <= e");
  MP_CHECK((long)r * q >= 4L * e, "orter: r q >= 4 e");
  MP_CHECK(r == 0 || (long)(r - 1) * q < 4L * e, "en kucuk orten");
  MP_END();
}

void p_scale_log_xf(void) {
  int x = nondet_int(), q = nondet_int();
  MP_ASSUME_TYPE(x >= -65535 && x <= 65535);
  MP_ASSUME_TYPE(q >= 4 && q <= 12);
  float f = app_scale_log_xf(x, q);
  float s = (float)q * 0.25f; /* FramePlan.ui_scale (step_pure: i2f(q) * 0.25f) */
  MP_CHECK(f == (float)(x * 4) / (float)q, "kenar = (float)(4x) / (float)q, tek yuvarlama");
  float g = f * s;
  /* Kesin esitlik GECERSIZ (CBMC karsi ornegi: iki yuvarlama); siniri: geri carpim x'in en cok bir ulp komsusu
     (|x| <= 65535: ulp <= 2^-8 piksel; kenar tamsayi oldugundan piksel merkezi (x + 0.5) kapsamasi degismez). */
  MP_CHECK(x == 0 ? g == 0.0f : (g == (float)x || g == f_next_up((float)x) || g == f_next_down((float)x)),
           "glScalef(q / 4) geri carpimi fiziksel x'in en cok bir ulp komsusu");
  MP_END();
}
