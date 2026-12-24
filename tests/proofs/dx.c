/* tests/proofs/dx.c: Direct3D 11 arka ucunun saf cekirdekleri (src/gfx_dx/*_pure.dats), patsopt'un URETTIGI C uzerinde.
   Ayni TU'ya tek uretilen birim girer: MP_UNIT_VERT / MP_UNIT_PATCH / MP_UNIT_HIST / MP_UNIT_FATE.
   Dizi sinirlari ve kose sayisi ust sinirlari TIPTEDIR; burada tipin goremedigi sira, deger ve bellek duzeni ispatlanir. */
#include "proof.h"

#if defined(MP_UNIT_VERT)
#include "gfx_dx_vert_pure_dats.c"
typedef R_gfx_dx_vert_pure__x__a vert_t;
typedef R_gfx_dx_vert_pure__scale__dock pen_t;
typedef R_gfx_dx_vert_pure__tag__a cmd_t;
typedef R_gfx_dx_vert_pure__draw__m step_t;
#define BATCH 3072
#define CMD 24
#define RING 65536
/* Tipte BATCH kose (dizi siniri orada ispatli); burada ispatin yazabilecegi kadari: n <= AT_MAX ve bir komut. */
#define AT_MAX 4
static vert_t vs[AT_MAX + CMD];

/* Giris duzeni (gfx_dx/gpu.dats) ve kose adimi kaydin bellek duzeniyle aynidir. */
void p_dx_vert_layout(void) {
  MP_CHECK(sizeof(vert_t) == 32, "kose 32 bayt (VERT_BYTES)");
  MP_CHECK(offsetof(vert_t, atslab__x) == 0 && offsetof(vert_t, atslab__y) == 4, "konum basta");
  MP_CHECK(offsetof(vert_t, atslab__u) == 8 && offsetof(vert_t, atslab__v) == 12, "doku koordinati 8'de (VERT_UV_AT)");
  MP_CHECK(offsetof(vert_t, atslab__r) == 16 && offsetof(vert_t, atslab__g) == 20 && offsetof(vert_t, atslab__b) == 24 &&
           offsetof(vert_t, atslab__a) == 28, "renk 16'da, r g b a sirasinda (VERT_COLOR_AT)");
  MP_CHECK(RING * sizeof(vert_t) == 2097152, "halka bayti (RING_BYTES)");
  MP_END();
}

/* Halka, tumevarim adimi. Degismez: son yenilemeden beri yazilan koseler tam [0, u). Keyfi k kosesi yeni yazilan
   [v, v + n) icindeyse ya halka yenilenmistir (surucu yeni bellek verir) ya da k hic yazilmamistir. */
void p_dx_ring(void) {
  int u = nondet_int(), n = nondet_int(), k = nondet_int();
  MP_ASSUME_TYPE(0 <= u && u <= RING && 0 <= n && n <= RING);
  __typeof__(S_ring_plan(u, n)) p = S_ring_plan(u, n);
  int mode = p.atslab__0, v = p.atslab__1, next = S_ring_after(v, n);
  MP_CHECK(mode == 4 || mode == 5, "D3D11_MAP_WRITE_DISCARD ya da D3D11_MAP_WRITE_NO_OVERWRITE");
  MP_CHECK(0 <= v && v + n <= RING, "yazilan her kose halkanin icinde");
  _Bool before = 0 <= k && k < u, now = v <= k && k < v + n;
  MP_CHECK(!(mode == 5 && before && now), "okunuyor olabilecek kose ezilmez");
  _Bool used = now || (mode == 5 && before);
  MP_CHECK(used == (0 <= k && k < next), "degismez: yazilanlar [0, next)");
  MP_CHECK(mode == 5 || u + n > RING, "yer varken yenilenmez");
  MP_END();
}

/* Ilkel -> ucgen, tumevarim adimi: ilkelin i. kosesi (i keyfi) verilir. Kose kimligi renginin dort bit desenidir; T(j) j.
   kosenin kimligi. Degismez INV(i): bekleyen koseler ilkelin turune ve i'ye gore sunlardir:
     QUADS i mod 4, TRIANGLES i mod 3 kose: son acik ilkelinkiler;  QUAD_STRIP: i < 2 ise ilk i kose, yoksa son 2 + (i mod 2);
     TRIANGLE_STRIP: ilk i kose ya da son 2;  TRIANGLE_FAN: ilk i kose ya da T(0) ve T(i - 1). */
enum { QUADS, QUAD_STRIP, FAN, TRIS, STRIP };
static float id[8]; /* i - 3 .. i ile T(0): asagidaki TK */
static vert_t any_vert(void) { vert_t v; return v; }
static int now_i;
static _Bool is(const vert_t *v, int j) { /* v, j. kosedir */
  int s = j == 0 ? 0 : now_i - j + 1;
  return f_bits(v->atslab__r) == f_bits(id[s]) && f_bits(v->atslab__g) == ~f_bits(id[s]);
}
static int waiting(int prim, int i) {
  switch (prim) {
    case QUADS: return i % 4;
    case TRIS: return i % 3;
    case QUAD_STRIP: return i < 2 ? i : 2 + i % 2;
    default: return i < 2 ? i : 2;
  }
}
static int held(int prim, int i, int k) { /* bekleyen k. kosenin sirasi */
  int n = waiting(prim, i);
  if (prim == FAN) return k == 0 ? 0 : i - 1;
  return i - n + k;
}
static _Bool inv(const pen_t *p, int prim, int i) {
  int n = waiting(prim, i);
  return p->atslab__n == n && (n < 1 || is(&p->atslab__p0, held(prim, i, 0))) && (n < 2 || is(&p->atslab__p1, held(prim, i, 1))) &&
         (n < 3 || is(&p->atslab__p2, held(prim, i, 2)));
}
#define TRI(at, a, b, c) (is(&vs[at], a) && is(&vs[(at) + 1], b) && is(&vs[(at) + 2], c))
/* Tur derleme sabitidir (PRIM): bes tur, bes ispat. */
#ifndef PRIM
#define PRIM QUADS
#endif
void p_dx_prims(void) {
  const int prim = PRIM;
  int i = nondet_int(), n = nondet_int();
  __CPROVER_assume(0 <= i && i <= 1000000);
  __CPROVER_assume(0 <= n && n <= AT_MAX);
  now_i = i;
  for (int k = 0; k < 8; k++) id[k] = nondet_float();
  /* i kucukken T(0) iki yolla da adlanir: ayni kimlik */
  for (int k = 1; k < 8; k++) if (i - k + 1 == 0) id[k] = id[0];
  pen_t p;
  p.atslab__scale = 1.0f;
  p.atslab__proj.atslab__ax = p.atslab__proj.atslab__ay = 0.25f;
  p.atslab__prim = TAG(prim);
  p.atslab__p0 = any_vert(), p.atslab__p1 = any_vert(), p.atslab__p2 = any_vert();
  p.atslab__n = nondet_int();
  p.atslab__tex = nondet_bool();
  __CPROVER_assume(inv(&p, prim, i));
  _Bool tex = p.atslab__tex;
  cmd_t c;
  c.atslab__tag = TAG(7); /* CmdVertexC */
  c.atslab__prim = TAG(0);
  c.atslab__x0 = c.atslab__y0 = c.atslab__x1 = c.atslab__y1 = 0.0f;
  float me = i == 0 ? id[0] : id[1];
  c.atslab__r = me, c.atslab__g = bits_f(~f_bits(me));
  __CPROVER_assume(f_bits(c.atslab__g) == ~f_bits(me));
  int old = nondet_int();
  __CPROVER_assume(0 <= old && old < n);
  uint32_t kept = f_bits(vs[n > 0 ? old : 0].atslab__r);
  step_t s = S_tri_cmd(&p, vs, n, c);
  int m = s.atslab__m, add = m - n, want = 0;
  if (prim == QUADS && i % 4 == 3) { want = 6; MP_CHECK(TRI(n, i - 3, i - 2, i - 1) && TRI(n + 3, i - 3, i - 1, i), "QUADS: (0 1 2) (0 2 3)"); }
  if (prim == QUAD_STRIP && i >= 3 && i % 2 == 1) {
    want = 6;
    MP_CHECK(TRI(n, i - 3, i - 2, i) && TRI(n + 3, i - 3, i, i - 1), "QUAD_STRIP: (0 1 3) (0 3 2)");
  }
  if (prim == FAN && i >= 2) { want = 3; MP_CHECK(TRI(n, 0, i - 1, i), "TRIANGLE_FAN: (0 i-1 i)"); }
  if (prim == TRIS && i % 3 == 2) { want = 3; MP_CHECK(TRI(n, i - 2, i - 1, i), "TRIANGLES: (0 1 2)"); }
  if (prim == STRIP && i >= 2) { want = 3; MP_CHECK(TRI(n, i - 2, i - 1, i), "TRIANGLE_STRIP: (i-2 i-1 i)"); }
  MP_CHECK(add == want, "eklenen kose sayisi: yalniz kapanan ucgenler");
  MP_CHECK(n == 0 || f_bits(vs[old].atslab__r) == kept, "bekleyen koseler degismez");
  MP_CHECK(!s.atslab__draw && (s.atslab__tex != 0) == tex, "yer varken birikir, eldeki doku kipiyle");
  now_i = i + 1; /* kimlik tablosu bir kose kayar */
  for (int k = 7; k > 1; k--) id[k] = id[k - 1];
  if (i + 1 >= 1) id[1] = nondet_float();
  id[2] = me;
  MP_CHECK(inv(&p, prim, i + 1), "degismez korunur");
  MP_END();
}

/* Birikme karari: butun n, m. Cizilmediyse bir komutluk yer vardir. */
void p_dx_keep(void) {
  int n = nondet_int(), m = nondet_int();
  _Bool tex = nondet_bool();
  MP_ASSUME_TYPE(0 <= n && n <= BATCH - CMD && n <= m && m <= n + CMD);
  step_t s = L_gfx_dx_vert_pure__step_keep(tex, n, m);
  MP_CHECK(s.atslab__m == m && (s.atslab__tex != 0) == tex, "sayi ve doku kipi aynen");
  MP_CHECK((s.atslab__draw != 0) == (m > BATCH - CMD), "yalniz bir komutluk yer kalmayinca cizilir");
  MP_END();
}

/* Taban: Begin bekleyeni siler, turu kurar; End siler. Doku kipi degisince bekleyenler ESKI kiple cizilir. */
static void mode_of(const int tag) {
  pen_t p;
  cmd_t c;
  int prim = nondet_int(), n = nondet_int();
  MP_ASSUME_TYPE(0 <= n && n <= BATCH - CMD && 0 <= p.atslab__n && p.atslab__n <= 3);
  __CPROVER_assume(0 <= prim && prim <= 4);
  p.atslab__prim = TAG(0), p.atslab__tex = nondet_bool();
  c.atslab__tag = TAG(tag), c.atslab__prim = TAG(prim);
  _Bool was = p.atslab__tex, on = tag == 9 ? 1 : tag == 0 ? 0 : was;
  step_t s = S_tri_cmd(&p, vs, n, c);
  MP_CHECK(p.atslab__n == 0, "bekleyen kose kalmaz");
  MP_CHECK(tag != 3 || p.atslab__prim == TAG(prim), "Begin turu kurar");
  MP_CHECK((p.atslab__tex != 0) == on, "gecerli doku kipi");
  MP_CHECK(s.atslab__m == n && (s.atslab__tex != 0) == was, "kose eklenmez; cizilecekler eski kipte");
  MP_CHECK((s.atslab__draw != 0) == (was != on), "yalniz kip degisince cizilir");
}
void p_dx_pen_modes(void) {
  int k = nondet_int();
  __CPROVER_assume(0 <= k && k <= 3);
  if (k == 0) mode_of(0);      /* State2D */
  else if (k == 1) mode_of(3); /* Begin */
  else if (k == 2) mode_of(8); /* End */
  else mode_of(9);             /* TexOn */
  MP_END();
}

/* Tile izdusumu: 1024 piksellik hedefte piksel siniri k TAM temsil edilir; 0. satirin kenari ust (+1), sutununki sol (-1). */
void p_dx_proj_tile(void) {
  int k = nondet_int();
  __CPROVER_assume(-4096 <= k && k <= 4096);
  __typeof__(S_proj_tile()) p = S_proj_tile();
  float x = S_proj_x(p, (float)k), y = S_proj_y(p, (float)k);
  MP_CHECK(((double)x + 1.0) * 512.0 == (double)k, "sutun k -> piksel k");
  MP_CHECK((1.0 - (double)y) * 512.0 == (double)k, "satir k -> piksel k (0 ustte)");
  MP_CHECK(S_proj_x(p, 0.0f) == -1.0f && S_proj_x(p, 1024.0f) == 1.0f && S_proj_y(p, 0.0f) == 1.0f && S_proj_y(p, 1024.0f) == -1.0f, "koseler");
  MP_END();
}

/* Piksel sinirlari: p. pikselin merkezi p + 1/2 (|deger| <= 16384; hata payi 2^-10 piksel = float'in bir adimi).
   Dolgu sutunu [x0, x1), dolgu satiri (y0, y1]; cizginin sag / alt siniri: sutun ceil(x) - 1, satir floor(y). */
void p_dx_edges(void) {
  float x = nondet_float();
  int p = nondet_int();
  __CPROVER_assume(-16384.0f <= x && x <= 16384.0f && -20000 <= p && p <= 20000);
  double c = (double)p + 0.5, v = (double)x, e = 0x1p-10;
  int a = L_gfx_dx_vert_pure__col_edge(x), b = L_gfx_dx_vert_pure__row_edge(x), l = L_gfx_dx_vert_pure__col_line(x), r = L_gfx_dx_vert_pure__row_line(x);
  MP_CHECK(p >= a ? c >= v - e : c < v + e, "dolgu sutunu: merkez sinirin saginda");
  MP_CHECK(p >= b ? c > v - e : c <= v + e, "dolgu satiri: merkez sinirin altinda");
  MP_CHECK(c != v || (p >= a && p < b), "merkezdeki kenar: sutun dahil, satir haric");
  MP_CHECK(p >= l ? (double)p >= v : (double)p < v, "cizgi sutunu ceil(x) - 1");
  MP_CHECK(p >= r ? (double)p > v - e : (double)p <= v + e, "cizgi satiri floor(y)");
  MP_END();
}

/* tie_down yalniz tam satir merkezindeki koseyi ve yalniz 1/256 piksel oynatir. */
void p_dx_tie(void) {
  float y = nondet_float();
  int k = nondet_int();
  __CPROVER_assume(-16384.0f <= y && y <= 16384.0f && -16384 <= k && k <= 16384);
  float t = L_gfx_dx_vert_pure__tie_down(y);
  MP_CHECK(t == y || t == y + 0.00390625f, "ya ayni ya 1/256 asagi");
  MP_CHECK((double)y != (double)k + 0.5 || (double)t == (double)k + 0.50390625, "merkezdeki kose kayar");
  __typeof__(S_float_floor_sat(y, 16384)) f = S_float_floor_sat(y - 0.5f, 65536);
  MP_CHECK(t == y || (double)f.atslab__1 == (double)(y - 0.5f), "baska kose kaymaz");
  MP_END();
}

#elif defined(MP_UNIT_PATCH)
#include "gfx_dx_patch_pure_dats.c"
typedef R_gfx_dx_patch_pure__slot__py patch_t;
/* Kopya koseleri: tile blogu (64 bx, 64 by), atlas yuvasi (64 (slot mod 64), 64 ((slot / 64) mod 64)). Ayni formulu defterin
   konumu (canvas/history_pure.dats slot_atlas) p_dx_spot_ref'te saglar. */
void p_dx_spot(void) {
  patch_t p;
  MP_ASSUME_TYPE(0 <= p.atslab__slot && p.atslab__slot < 65536 && 0 <= p.atslab__bx && p.atslab__bx < 16 && 0 <= p.atslab__by && p.atslab__by < 16);
  __typeof__(S_patch_spot(p)) s = S_patch_spot(p);
  MP_CHECK(s.atslab__tx.atslab__lo == 64u * (unsigned)p.atslab__bx && s.atslab__ty.atslab__lo == 64u * (unsigned)p.atslab__by, "tile blogu");
  MP_CHECK(s.atslab__ax.atslab__lo == 64u * ((unsigned)p.atslab__slot % 64u) && s.atslab__ay.atslab__lo == 64u * ((unsigned)p.atslab__slot / 64u % 64u), "atlas yuvasi");
  MP_CHECK(s.atslab__tx.atslab__hi == s.atslab__tx.atslab__lo + 64 && s.atslab__ty.atslab__hi == s.atslab__ty.atslab__lo + 64 &&
           s.atslab__ax.atslab__hi == s.atslab__ax.atslab__lo + 64 && s.atslab__ay.atslab__hi == s.atslab__ay.atslab__lo + 64, "64 piksel");
  MP_END();
}
void p_dx_dock_rect(void) {
  R_gfx_dx_patch_pure__px0__win_w d;
  R_gfx_dx_patch_pure__x0__y1 r;
  int w = nondet_int(), h = nondet_int(), x = nondet_int();
  d.atslab__px0 = nondet_int(), d.atslab__px1 = nondet_int(), d.atslab__pw = nondet_int(), d.atslab__ph = nondet_int(), d.atslab__win_w = nondet_int();
  MP_ASSUME_TYPE(1 <= w && w <= 16384 && 1 <= h && h <= 16384);
  _Bool some = S_dock_rect(d, w, h, &r);
  _Bool in = 0 <= x && x < w && d.atslab__px0 <= x && x < d.atslab__px1 && d.atslab__ph > 0;
  MP_CHECK(some || !in, "bos: hicbir sutun yok");
  MP_CHECK(!some || in == (x >= 0 && r.atslab__x0 <= (unsigned)x && (unsigned)x < r.atslab__x1), "sutunlar: dock ile pencerenin kesisimi");
  MP_CHECK(!some || (int)r.atslab__y1 == (d.atslab__ph < h ? d.atslab__ph : h), "satirlar");
  MP_END();
}

#elif defined(MP_UNIT_HIST)
#include "canvas_history_pure_dats.c"
void p_dx_spot_ref(void) {
  int slot = nondet_int();
  MP_ASSUME_TYPE(0 <= slot && slot < 65536);
  __typeof__(L_canvas_history_pure__slot_atlas(slot)) s = L_canvas_history_pure__slot_atlas(slot);
  MP_CHECK(s.atslab__0 == slot / 4096 && s.atslab__1 == 64 * (slot % 64) && s.atslab__2 == 64 * (slot / 64 % 64), "atlas, ax, ay");
  MP_END();
}

#elif defined(MP_UNIT_FATE)
#include "gfx_dx_fate_pure_dats.c"
typedef R_gfx_dx_fate_pure__lost__short health_t;
/* Butun 2^32 HRESULT: sinif, durumun gecisi. Kurucu sirasi: Ok, Occluded, NoMemory, Lost, Failed. */
void p_dx_hr(void) {
  int r = nondet_int();
  uint32_t u = (uint32_t)nondet_uint();
  __CPROVER_assume((long long)r == ((long long)u ^ 0x80000000LL) - 0x80000000LL);
  _Bool lost = u == 0x887A0005u || u == 0x887A0006u || u == 0x887A0007u || u == 0x887A0020u;
  void *k = S_hr_kind(r);
  MP_CHECK((k == TAG(1)) == (u == 0x087A0001u), "DXGI_STATUS_OCCLUDED");
  MP_CHECK((k == TAG(2)) == (u == 0x8007000Eu), "E_OUTOFMEMORY");
  MP_CHECK((k == TAG(3)) == lost, "REMOVED, HUNG, RESET, DRIVER_INTERNAL_ERROR");
  MP_CHECK((k == TAG(0) || k == TAG(1)) == (r >= 0) && (S_hr_ok(r) != 0) == (r >= 0), "SUCCEEDED");
  health_t h;
  h.atslab__lost = nondet_bool(), h.atslab__told = nondet_bool(), h.atslab__short = nondet_bool();
  health_t a = S_health_after(h, r);
  MP_CHECK((a.atslab__lost != 0) == (h.atslab__lost || lost), "aygit gittiyse geri gelmez; yalniz kayip donusler goturur");
  MP_CHECK((a.atslab__told != 0) == (h.atslab__told != 0) && (a.atslab__short != 0) == (h.atslab__short != 0), "oteki alanlar ayni");
  MP_CHECK((S_health_news(a) != 0) == (a.atslab__lost && !a.atslab__told) && !S_health_news(S_health_told(a)), "kayip bir kez loglanir");
  MP_END();
}
/* Boyut karari: Keep, Make, TooBig. */
void p_dx_fit(void) {
  int ow = nondet_int(), oh = nondet_int(), w = nondet_int(), h = nondet_int();
  _Bool seen = nondet_bool();
  health_t e;
  e.atslab__lost = nondet_bool(), e.atslab__told = nondet_bool(), e.atslab__short = nondet_bool();
  __typeof__(S_fit_plan(ow, oh, w, h, seen, e)) p = S_fit_plan(ow, oh, w, h, seen, e);
  _Bool keep = e.atslab__lost || w < 1 || h < 1 || (seen && w == ow && h == oh), big = w > 16384 || h > 16384;
  MP_CHECK(p.atslab__act == TAG(keep ? 0 : big ? 2 : 1), "karar");
  MP_CHECK(keep || big || (p.atslab__w == w && p.atslab__h == h), "kurulan boy istenen boy");
  MP_CHECK(1 <= p.atslab__w && p.atslab__w <= 16384 && 1 <= p.atslab__h && p.atslab__h <= 16384, "ResizeBuffers'a 0 gitmez");
  MP_END();
}
#endif
