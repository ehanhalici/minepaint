/* tests/proofs/kern_gfx_cpu.c: CPU cizim arka ucunun saf cekirdekleri (src/gfx_cpu/*_pure.dats, uretilen C).
   Ayni TU'ya tek uretilen birim girer: MP_UNIT_DABK / MP_UNIT_PATCH / MP_UNIT_FRAME / MP_UNIT_RASTER / MP_UNIT_BLOCKS.

   Sinirlar (dizi disi erisim), tasma ve on-carpilmis degismez TIPTEDIR; burada tipin goremedigi degerler ispatlanir.
   Kucuk ayrik uzaylar (ornek agirliklari, kenar aramasi, kirli blok kenarlari) tam sayimladir: tests/gfx_cpu/exact_main.c.
   Piksel denklemleri dongulerin KENDISI tek ogeyle (n = 1) cagrilarak ispatlanir: dongu her ogede ayni govdeyi yurutur
   (metrik n - i), kopya formul yoktur. */
#include "proof.h"

#if defined(MP_UNIT_DABK)
#include "gfx_cpu_dab_kern_pure_dats.c"
typedef R_gfx_cpu_dab_kern_pure__pb__pa tpx;
typedef R_gfx_cpu_dab_kern_pure__ca__cb src_t;
typedef R_gfx_cpu_dab_kern_pure__u0__hard row_t;
typedef R_gfx_cpu_dab_kern_pure__pr__pa rgba_t; /* kullanilmaz: kayit adi tekligi denetimi */

/* Tile pikseli ve kaynak: gfx_cpu/px.sats TilePixel, Src degismezleri. */
static tpx any_tpx(void) {
  tpx p;
  p.atslab__pb = nondet_uchar(), p.atslab__pg = nondet_uchar(), p.atslab__pr = nondet_uchar(), p.atslab__pa = nondet_uchar();
  MP_ASSUME_TYPE(p.atslab__pr <= p.atslab__pa && p.atslab__pg <= p.atslab__pa && p.atslab__pb <= p.atslab__pa);
  return p;
}
static src_t any_src(void) {
  src_t c;
  c.atslab__ca = nondet_int(), c.atslab__cr = nondet_int(), c.atslab__cg = nondet_int(), c.atslab__cb = nondet_int();
  MP_ASSUME_TYPE(0 <= c.atslab__cr && 0 <= c.atslab__cg && 0 <= c.atslab__cb && c.atslab__cr <= c.atslab__ca &&
                 c.atslab__cg <= c.atslab__ca && c.atslab__cb <= c.atslab__ca && c.atslab__ca <= 32640);
  return c;
}

/* blend_px, kapsama 0: piksel degismez (dongu dalsizdir; kapsama disi piksel bu yuzden ayni kalir). */
void p_blend_zero(void) {
  tpx p = any_tpx();
  tpx q = S_blend_px__inst1(p, any_src(), 0);
  MP_CHECK(q.atslab__pa == p.atslab__pa && q.atslab__pr == p.atslab__pr && q.atslab__pg == p.atslab__pg &&
           q.atslab__pb == p.atslab__pb, "s = 0: piksel ayni");
  MP_END();
}

/* blend_px: her kanal gercek degere EN YAKIN tamsayidir: |2^23 c' - (cq s + 128 c (65536 - s))| <= 2^22, yani hata
   <= 1/2 (1/255 kanal biriminde). Dort kanal ayni denklemdir; hepsi denetlenir. */
void p_blend_nearest(void) {
  tpx p = any_tpx();
  src_t c = any_src();
  int s = nondet_int();
  MP_ASSUME_TYPE(0 <= s && s <= 65536);
  tpx q = S_blend_px__inst1(p, c, s);
  int k = 65536 - s;
#define NEAREST(ch, cq, d) do { int e = 8388608 * (int)(ch) - ((cq) * s + (int)(d) * k * 128); \
    MP_CHECK(-4194304 <= e && e <= 4194304, "en yakin"); } while (0)
  NEAREST(q.atslab__pa, c.atslab__ca, p.atslab__pa);
  NEAREST(q.atslab__pr, c.atslab__cr, p.atslab__pr);
  NEAREST(q.atslab__pg, c.atslab__cg, p.atslab__pg);
  NEAREST(q.atslab__pb, c.atslab__cb, p.atslab__pb);
  MP_END();
}

/* Sekizde bir katlama: (hi, lo) deger olarak ayni kalir (yalniz sifirin isareti degisebilir; kapsamayi etkilemez): u -> -u, v -> -v, u <-> v (16 kenarli cokgenin simetrileri), her
   sonlu cift; 0 <= lo <= hi. poly_dist yalniz (hi, lo)'ya baglidir, yani d de ayni kalir. Geometrik esdegerlik (ilk
   sekizde birde iki kenarin destek fonksiyonu): dosya sonundaki yazili ispat. */
void p_poly_folding(void) {
  float u = nondet_float(), v = nondet_float();
  __CPROVER_assume(f_finite(u) && f_finite(v));
#define FHI L_gfx_cpu_dab_kern_pure__fold_hi
#define FLO L_gfx_cpu_dab_kern_pure__fold_lo
  float hi = FHI(u, v), lo = FLO(u, v);
  MP_CHECK(hi == FHI(-u, v) && lo == FLO(-u, v), "u -> -u");
  MP_CHECK(hi == FHI(u, -v) && lo == FLO(u, -v), "v -> -v");
  MP_CHECK(hi == FHI(v, u) && lo == FLO(v, u), "u <-> v");
  MP_CHECK(0.0f <= lo && lo <= hi, "0 <= lo <= hi");
  MP_END();
}

/* Kapsama: d > 1 (cokgen disi) ya da NaN -> 0; merkezde (d = 0, hard < 0) opaklik; her opq, hard in [0, 1] (hard = -1:
   sert cekirdek yok) ve her d >= 0 icin [0, 65536], NaN yok. */
void p_cover(void) {
  row_t w;
  w.atslab__u0 = nondet_float(), w.atslab__du = nondet_float(), w.atslab__v0 = nondet_float(), w.atslab__dv = nondet_float();
  w.atslab__opq = nondet_float(), w.atslab__hard = nondet_float();
  __CPROVER_assume(0.0f <= w.atslab__opq && w.atslab__opq <= 1.0f);
  __CPROVER_assume((0.0f <= w.atslab__hard && w.atslab__hard <= 1.0f) || w.atslab__hard == -1.0f);
  float d = nondet_float();
  float a = L_gfx_cpu_dab_kern_pure__dab_alpha(w, d);
  int s = L_gfx_cpu_dab_kern_pure__cover_of(a);
  MP_CHECK(!(d > 1.0f || f_isnan(d)) || s == 0, "d > 1 ya da NaN: kapsama 0");
  MP_CHECK(!(d >= 0.0f) || (0.0f <= a && a <= 1.0f), "d >= 0: alfa [0, 1]");
  MP_CHECK(!(d == 0.0f && w.atslab__hard < 0.0f) || a == w.atslab__opq, "merkez: opaklik");
  MP_END();
}

/* px_bound: blok araligindaki [lo, hi] bir piksel satir araliginin DISINDA birakildiysa merkezi dab merkezinden r + 1'den
   uzaktir. Dab merkezi ve r: tile'a degen her dab (|c| <= 2^20, r <= 2^20). */
void p_px_bound(void) {
  float c = nondet_float(), r = nondet_float();
  int b0 = nondet_int(), b1 = nondet_int(), x = nondet_int();
  __CPROVER_assume(-1048576.0f <= c && c <= 1048576.0f && 0.0f <= r && r <= 1048576.0f);
  MP_ASSUME_TYPE(0 <= b0 && b0 <= b1 && b1 < 16);
  int lo = b0 * 64, hi = b1 * 64 + 63;
  __CPROVER_assume(lo <= x && x <= hi);
  int x0 = L_gfx_cpu_dab_kern_pure__px_bound(c - r - 1.0f, lo, hi);
  int x1 = L_gfx_cpu_dab_kern_pure__px_bound(c + r + 1.0f, lo, hi);
  double m = (double)x + 0.5;
  MP_CHECK(x >= x0 || m < (double)c - (double)r - 1.0, "soldan atlanan piksel r + 1'den uzak");
  MP_CHECK(x <= x1 || m > (double)c + (double)r + 1.0, "sagdan atlanan piksel r + 1'den uzak");
  MP_END();
}
#endif

#if defined(MP_UNIT_BLOCKS)
#include "canvas_history_pure_dats.c"
typedef R_canvas_history_pure__fx__fy fbopt_t;
typedef __typeof__(S_disk_blocks(*(fbopt_t *)0, 0.0f)) blocks_t;

/* disk_blocks: tile'in merkezi diskin icinde kalan HER pikseli donen bloklardadir (geri al gecmisine kaydedilir). */
void p_disk_blocks(void) {
  fbopt_t c;
  c.atslab__fx = nondet_float(), c.atslab__fy = nondet_float();
  float r = nondet_float();
  int x = nondet_int(), y = nondet_int();
  __CPROVER_assume(-1048576.0f <= c.atslab__fx && c.atslab__fx <= 1048576.0f && -1048576.0f <= c.atslab__fy &&
                   c.atslab__fy <= 1048576.0f && 0.0f <= r && r <= 1048576.0f);
  __CPROVER_assume(0 <= x && x < 1024 && 0 <= y && y < 1024);
  double dx = (double)x + 0.5 - (double)c.atslab__fx, dy = (double)y + 0.5 - (double)c.atslab__fy;
  __CPROVER_assume(-(double)r <= dx && dx <= (double)r && -(double)r <= dy && dy <= (double)r);
  blocks_t b = S_disk_blocks(c, r);
  MP_CHECK(b.atslab__any, "diske degen tile: bloklar var");
  MP_CHECK(b.atslab__bx0 * 64 <= x && x < b.atslab__bx1 * 64 + 64, "sutun bloklarda");
  MP_CHECK(b.atslab__by0 * 64 <= y && y < b.atslab__by1 * 64 + 64, "satir bloklarda");
  MP_END();
}
#endif

#if defined(MP_UNIT_PATCH)
#include "gfx_cpu_patch_kern_pure_dats.c"
typedef R_gfx_cpu_patch_kern_pure__pb__pa tpx;
static int same(tpx a, tpx b) {
  return a.atslab__pa == b.atslab__pa && a.atslab__pr == b.atslab__pr && a.atslab__pg == b.atslab__pg && a.atslab__pb == b.atslab__pb;
}
#define ROW 64

/* swap_row: 64 oge tam yer degistirir; iki kez uygulamak ozdesliktir (geri al + yinele). save_row: yuva satiri tile satiri
   olur, tile degismez. Satir taban indeksleri cagirana aittir (tipte dizi icinde); ardisik satirlar tile'da 1024, yuvada
   64 aralikla baslar, yani 64 ogelik satirlar ayriktir: blogun takasi satir takaslarinin birlesimidir. */
void p_patch_swap(void) {
  tpx a[ROW], b[ROW], a0[ROW], b0[ROW];
  for (int i = 0; i < ROW; i++) {
    a[i].atslab__pa = nondet_uchar(), a[i].atslab__pr = nondet_uchar(), a[i].atslab__pg = nondet_uchar(), a[i].atslab__pb = nondet_uchar();
    b[i].atslab__pa = nondet_uchar(), b[i].atslab__pr = nondet_uchar(), b[i].atslab__pg = nondet_uchar(), b[i].atslab__pb = nondet_uchar();
    a0[i] = a[i], b0[i] = b[i];
  }
  int k = nondet_int();
  __CPROVER_assume(0 <= k && k < ROW);
  L_gfx_cpu_patch_kern_pure__swap_row(a, b, 0, 0, 0);
  MP_CHECK(same(a[k], b0[k]) && same(b[k], a0[k]), "takas");
  L_gfx_cpu_patch_kern_pure__swap_row(a, b, 0, 0, 0);
  MP_CHECK(same(a[k], a0[k]) && same(b[k], b0[k]), "iki takas = ozdeslik");
  L_gfx_cpu_patch_kern_pure__save_row(a, b, 0, 0, 0);
  MP_CHECK(same(a[k], a0[k]) && same(b[k], a0[k]), "kayit");
  MP_END();
}
#endif

#if defined(MP_UNIT_FRAME)
#include "gfx_cpu_frame_pure_dats.c"
typedef R_gfx_cpu_frame_pure__pb__pa tpx;
typedef R_gfx_cpu_frame_pure__xb__xx xpx;
typedef R_gfx_cpu_frame_pure__xs__zoom map_t;

static tpx any_tpx(void) {
  tpx p;
  p.atslab__pb = nondet_uchar(), p.atslab__pg = nondet_uchar(), p.atslab__pr = nondet_uchar(), p.atslab__pa = nondet_uchar();
  MP_ASSUME_TYPE(p.atslab__pr <= p.atslab__pa && p.atslab__pg <= p.atslab__pa && p.atslab__pb <= p.atslab__pa);
  return p;
}
static xpx any_xpx(void) {
  xpx p;
  p.atslab__xb = nondet_uchar(), p.atslab__xg = nondet_uchar(), p.atslab__xr = nondet_uchar(), p.atslab__xx = 0;
  return p;
}

/* Bellek duzeni (little-endian): XPixel = 0x00RRGGBB (TrueColor maskeleri), TilePixel = 0xAARRGGBB. Butun degerler. */
void p_layout(void) {
  xpx x = any_xpx();
  tpx t = any_tpx();
  uint32_t ux, ut;
  _Static_assert(sizeof x == 4 && sizeof t == 4, "dort bayt");
  memcpy(&ux, &x, 4), memcpy(&ut, &t, 4);
  MP_CHECK(ux == ((uint32_t)x.atslab__xr << 16 | (uint32_t)x.atslab__xg << 8 | x.atslab__xb), "XPixel");
  MP_CHECK(ut == ((uint32_t)t.atslab__pa << 24 | (uint32_t)t.atslab__pr << 16 | (uint32_t)t.atslab__pg << 8 | t.atslab__pb),
           "TilePixel");
  MP_END();
}

/* exact_row (tek piksel): c' = c + d (255 - a) / 255 en yakin tamsayi; a = 0 -> hedef ayni; a = 255 -> kaynak. */
void p_onto_exact(void) {
  tpx p = any_tpx();
  xpx d = any_xpx(), f = d;
  L_gfx_cpu_frame_pure__exact_row(&f, &p, 0, 0, 1, 0);
  int k = 255 - (int)p.atslab__pa;
#define ONTO(out, c, dd) do { int e = 255 * ((int)(out) - (int)(c)) - (int)(dd) * k; \
    MP_CHECK(-127 <= e && e <= 127, "en yakin"); } while (0)
  ONTO(f.atslab__xr, p.atslab__pr, d.atslab__xr);
  ONTO(f.atslab__xg, p.atslab__pg, d.atslab__xg);
  ONTO(f.atslab__xb, p.atslab__pb, d.atslab__xb);
  MP_CHECK(f.atslab__xx == 0, "bos bayt 0");
  MP_CHECK(p.atslab__pa != 0 || (f.atslab__xr == d.atslab__xr && f.atslab__xg == d.atslab__xg && f.atslab__xb == d.atslab__xb),
           "saydam: hedef ayni");
  MP_CHECK(p.atslab__pa != 255 || (f.atslab__xr == p.atslab__pr && f.atslab__xg == p.atslab__pg && f.atslab__xb == p.atslab__pb),
           "opak: kaynak");
  MP_END();
}

static map_t any_map(void) {
  map_t m;
  m.atslab__xs = nondet_float(), m.atslab__ys = nondet_float(), m.atslab__inv = nondet_float(), m.atslab__zoom = nondet_float();
  return m;
}

/* onto_line hizli yolu: map_whole (olcek 1, sol kenar tam piksel) ve iki uc kirpilmamis ise ARADAKI her pikselde
   agirlik 0'dir ve teksel i0 + i'dir; exact_row genel yolla ayni tekseli bindirir (p_weights: agirlik 0'da genel yol da o tekseldir). */
void p_sample_exact(void) {
  map_t m = any_map();
  __CPROVER_assume(L_gfx_cpu_frame_pure__map_whole(m));
  int x0 = nondet_int(), n = nondet_int(), i = nondet_int();
  MP_ASSUME_TYPE(0 <= x0 && x0 <= 8192 && 1 <= n && n <= 8192 && x0 + n <= 8192);
  __CPROVER_assume(0 <= i && i < n);
  int k0 = L_gfx_cpu_frame_pure__sample_col(m, x0), i0 = k0 / 256;
  __CPROVER_assume(k0 == i0 * 256 && i0 + n <= 1024 && L_gfx_cpu_frame_pure__sample_col(m, x0 + n - 1) == (i0 + n - 1) * 256);
  MP_CHECK(L_gfx_cpu_frame_pure__sample_col(m, x0 + i) == (i0 + i) * 256, "ara piksel: agirlik 0, teksel i0 + i");
  MP_END();
}

/* edge_px: tekduze (komsu sekillerin ortak kenari ayni float -> ayni piksel; araliklar ne bosluk ne ortusme verir) ve
   dogru: kenardan once kalan pikselin merkezi kenarin en cok 2^-11 sagindadir, sonraki pikselinki en cok 2^-11 solunda. */
void p_edge_px(void) {
  float x = nondet_float(), y = nondet_float();
  int a = S_edge_px(x), b = S_edge_px(y), p = nondet_int();
  MP_CHECK(0 <= a && a <= 8192, "aralik");
  MP_CHECK(!(x <= y) || a <= b, "tekduze");
  __CPROVER_assume(0 <= p && p < 8192 && !f_isnan(x));
  MP_CHECK(p >= a || (double)p + 0.5 <= (double)x + 0x1p-11, "onceki piksel kenarin solunda");
  MP_CHECK(p < a || (double)p + 0.5 >= (double)x - 0x1p-11, "sonraki piksel kenarin saginda");
  MP_END();
}

/* dirty_clip kapsamasi. Kenar w = zoom * u, p = offset_of(x, m0) pikselin tile kenarina uzakligi olsun.
   1. adim (yalniz toplama, asagidaki uc lemma): x edge_before(m0, w)'den kucukse p <= w - 1; edge_after(m0, w)'den kucuk
   degilse p >= w + 1. Zincir (gercek sayilar): edge_before disi -> x + 1/2 <= e + 2^-11 (p_edge_px; e, kenarin float'i),
   e <= m0 + w - 2 + 2^-5 (p_dirty_sum), p <= x + 1/2 - m0 + 2^-7 (p_dirty_offset); toplam p <= w - 2 + 2^-5 + 2^-7 + 2^-11
   < w - 1. Sag kenar simetriktir.
   2. adim (butun zoom ve blok kenarlari, tam sayim: tests/gfx_cpu/exact_main.c dirty): p <= w - 1 ya da p >= w + 1 olan
   ornek kirli blogun tekselini okumaz. Ikisi birlikte: kirli tekseli okuyan her piksel dikdortgendedir.
   m0: tile ekranda iken |m0| <= 2^16; |w| <= 50 * 1025. */
void p_dirty_offset(void) {
  float m0 = nondet_float();
  int x = nondet_int();
  MP_ASSUME_TYPE(0 <= x && x < 8192);
  __CPROVER_assume(-65536.0f <= m0 && m0 <= 65536.0f);
  double e = (double)L_gfx_cpu_frame_pure__offset_of(x, m0) - (((double)x + 0.5) - (double)m0);
  MP_CHECK(-0x1p-7 <= e && e <= 0x1p-7, "uzaklik hatasi <= 2^-7");
  MP_END();
}
/* Kenar pikseli edge_px(e)'dir, e = edge_before_at / edge_after_at. */
void p_dirty_sum(void) {
  float m0 = nondet_float(), w = nondet_float();
  __CPROVER_assume(-65536.0f <= m0 && m0 <= 65536.0f && -51250.0f <= w && w <= 51250.0f);
  double s = (double)m0 + (double)w;
  double a = (double)L_gfx_cpu_frame_pure__before_at(m0, w) - (s - 2.0), b = (double)L_gfx_cpu_frame_pure__after_at(m0, w) - (s + 2.0);
  MP_CHECK(-0x1p-5 <= a && a <= 0x1p-5, "onceki kenar hatasi <= 2^-5");
  MP_CHECK(-0x1p-5 <= b && b <= 0x1p-5, "sonraki kenar hatasi <= 2^-5");
  MP_END();
}
#endif

#if defined(MP_UNIT_RASTER)
#include "gfx_cpu_raster_pure_dats.c"
typedef R_gfx_cpu_raster_pure__xb__xx xpx;
typedef R_gfx_cpu_raster_pure__sr__s ssrc_t;
typedef R_gfx_cpu_raster_pure__a__dy edge_t;

/* flat_row (tek piksel; over_px butun arayuz ilkellerinin karisimi): en yakin tamsayi; s = 0 -> ayni; s = 65536 -> cq/128. */
void p_over(void) {
  xpx d, f;
  ssrc_t c;
  d.atslab__xb = nondet_uchar(), d.atslab__xg = nondet_uchar(), d.atslab__xr = nondet_uchar(), d.atslab__xx = 0;
  c.atslab__sr = nondet_int(), c.atslab__sg = nondet_int(), c.atslab__sb = nondet_int(), c.atslab__s = nondet_int();
  MP_ASSUME_TYPE(0 <= c.atslab__sr && c.atslab__sr <= 32640 && 0 <= c.atslab__sg && c.atslab__sg <= 32640 &&
                 0 <= c.atslab__sb && c.atslab__sb <= 32640 && 0 <= c.atslab__s && c.atslab__s <= 65536);
  f = d;
  L_gfx_cpu_raster_pure__flat_row(&f, 0, 1, 0, c);
  int s = c.atslab__s, k = 65536 - s;
#define OVER(out, q, dd) do { int e = 8388608 * (int)(out) - ((q) * s + (int)(dd) * k * 128); \
    MP_CHECK(-4194304 <= e && e <= 4194304, "en yakin"); MP_CHECK(s != 0 || (out) == (dd), "s = 0: ayni"); } while (0)
  OVER(f.atslab__xr, c.atslab__sr, d.atslab__xr);
  OVER(f.atslab__xg, c.atslab__sg, d.atslab__xg);
  OVER(f.atslab__xb, c.atslab__sb, d.atslab__xb);
  MP_CHECK(f.atslab__xx == 0, "bos bayt 0");
  MP_END();
}

/* q8_edge: merkezi (256 p + 128) q'dan KESIN buyuk olan en kucuk piksel, goruntuye kirpik; her q. */
void p_q8_edge(void) {
  int q = nondet_int(), p = nondet_int();
  MP_ASSUME_TYPE(-16777216 <= q && q <= 16777216);
  int k = L_gfx_cpu_raster_pure__q8_edge(q);
  __CPROVER_assume(0 <= p && p < 8192);
  MP_CHECK(0 <= k && k <= 8192, "aralik");
  MP_CHECK((p >= k) == (256 * p + 128 > q), "p >= kenar <-> merkez kesin sonra");
  MP_END();
}
#endif

/* --- Yazili ispatlar (makine ispati yalniz sayisal adimlari kapsar) ---

   (G1) poly_dist = 16 kenarli yelpazenin olcegi. Cokgen P'nin koseleri v_k = (cos, sin)(k pi / 8), k = 0..15 (tablolar:
   canvas/dab_pure.dats fan_cos / fan_sin, tests/fmath tam sayim). Komsu iki koseyi birlestiren kenarin birim dis normali
   n_k = (cos, sin)((2 k + 1) pi / 16), merkeze uzakligi cos(pi / 16)'dir; P bu 16 yari duzlemin kesisimidir, yani
     p in t P  <->  max_k p.n_k <= t cos(pi / 16);   d(p) := max_k p.n_k / cos(pi / 16).
   P, eksenlere ve u = v dogrusuna gore simetriktir: d(p) = d(hi, lo) (p_poly_folding). 0 <= lo <= hi iken p'nin acisi
   [0, pi / 4]'tedir; p.n_k = |p| cos(aci farki), en buyuk degeri acisi en yakin normalde alir: n_0 (pi / 16) ya da n_1
   (3 pi / 16). Bolunce
     p.n_0 / cos(pi / 16) = hi + lo tan(pi / 16)                                   (d1)
     p.n_1 / cos(pi / 16) = hi cos(3 pi / 16) / cos(pi / 16) + lo sin(3 pi / 16) / cos(pi / 16)      (d2).
   Yelpazenin (0, v_k, v_{k+1}) ucgeninde p'nin merkez agirligi 1 - d(p)'dir (agirlik merkezde 1, karsi kenarda 0 ve
   dogrusal; d de merkezde 0, kenarda 1 ve o kesitte dogrusal): GL'nin kose renklerinden enterpole ettigi alfa
   opaque (1 - d)'dir (dab_alpha a2; koseler: kern_canvas.c p_dab_shade).

   (G2) Satir ve sutun araligi disinda birakilan piksel boyanmaz. p_px_bound: merkezi dab merkezinden dab_reach + 1'den
   uzaktir. Donme uzakligi korur, ters olcek (sx, sy <= max(1, sx, sy)) dab_reach'in icerdigi carpandan fazla kuculmez:
   dab uzayinda |p| >= (R + 1) / R, R = dab_reach. P birim dairenin icindedir (koseler daire ustunde), yani
   d(p) >= |p| >= 1 + 1 / R. deg_cos_sin (2^-23), iki bolme, iki carpim ve toplamin goreli hatasi 2^-19'dan kucuktur;
   R <= 4000 iken 1 / R > 2^-12. Hesaplanan d > 1, kapsama 0 (p_cover).

   (G3) right_of p'de tekduzedir ve tamsayi karsilastirmasina esittir. |256 p + 128 - ax| < 2^25 ve 0 <= dy <= 2^25 (Q8
   tipi): carpim 2^53'ten kucuk bir tamsayidir, binary64'te temsil edilir ve IEEE 754 dogru yuvarlamasi kesin degeri
   verir; n = (yc - ay) dx icin de ayni. Tamsayilarda p -> p + 1 carpimi 256 dy >= 0 artirir. (CBMC'de iki double carpiminin
   karsilastirmasi bitmedi: ASSUMPTIONS.md.) */
