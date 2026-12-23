/* tests/proofs/kern_canvas.c: src/canvas/{dab_pure,view_pure,stroke_pure,tile_pure}.dats saf cekirdekleri (uretilen C).
   Ayni TU'ya tek uretilen birim girer: MP_UNIT_DAB / MP_UNIT_VIEW / MP_UNIT_MARK / MP_UNIT_HIST / MP_UNIT_STROKE / MP_UNIT_TILE (manifest -D). */
#include "proof.h"

#if defined(MP_UNIT_DAB)
#include "canvas_dab_pure_dats.c"
#define TCM 1048576 /* TILE_COORD_MAX (canvas/layer_box.sats) */

typedef __typeof__(L_canvas_dab_pure__tile_of(0.0f, 0.0f)) bint;
typedef __typeof__(L_canvas_dab_pure__calc_tile_bounds(0.0f, 0.0f, 0.0f)) tbounds;

/* tile_of(v, 0): her float icin tanimsiz float->int yok, kabulde [-TCM, TCM] ve tile = floor(v / 1024); kabul <->
   -TCM * 1024 <= v < (TCM + 1) * 1024 (eski floorf(v / 1024) + kesme ozelligi ayni). */
void p_tile_coord_of(void) {
  float v = nondet_float();
  bint r = L_canvas_dab_pure__tile_of(v, 0.0f);
  int t = r.atslab__1;
  MP_CHECK(t >= -TCM && t <= TCM, "tile_of in [-TCM, TCM]");
  MP_CHECK(r.atslab__0 == ((double)v >= -(double)TCM * 1024.0 && (double)v < ((double)TCM + 1.0) * 1024.0),
           "kabul <-> aralik");
  MP_CHECK(r.atslab__0 || t == 0, "ret 0");
  MP_CHECK(!r.atslab__0 || ((double)t * 1024.0 <= (double)v && (double)v < (double)t * 1024.0 + 1024.0), "taban");
  MP_END();
}

/* calc_tile_bounds: her (x, y, r) icin UB yok (bolme 1024 literal, floorf, kesme, tamsayi farki); gecerliyse koordinatlar
   [-TCM, TCM], genislik <= 16; r >= 0 (NaN degil) ve x, y sonlu iken min <= max. */
void p_calc_tile_bounds(void) {
  float x = nondet_float(), y = nondet_float(), r = nondet_float();
  tbounds b = L_canvas_dab_pure__calc_tile_bounds(x, y, r);
  if (b.atslab__0) {
    MP_CHECK(b.atslab__1 >= -TCM && b.atslab__2 <= TCM && b.atslab__3 >= -TCM && b.atslab__4 <= TCM, "aralik");
    MP_CHECK(b.atslab__2 - b.atslab__1 <= 16 && b.atslab__4 - b.atslab__3 <= 16, "genislik <= 16");
    MP_CHECK(!(r >= 0.0f) || (b.atslab__1 <= b.atslab__2 && b.atslab__3 <= b.atslab__4), "r >= 0 -> min <= max");
  } else {
    MP_CHECK(b.atslab__1 == 0 && b.atslab__2 == 0 && b.atslab__3 == 0 && b.atslab__4 == 0, "ret sifir");
  }
  MP_END();
}

/* dab_plan -> GL kabugu (gfx_gl/gl_store.dats gfx_dab): glTranslatef/glRotatef/glColor4f yalniz verdict DabDraw
   iken cagrilir (DabRejected/DabNoop kollari bos). Dab TAM SIMGESEL (her alan her float; motorun dab_of'u ureticidir,
   kern_dab.c), hedef her MpTarget. Kurucu etiketleri (bildirim sirasi): DabExtent DabFinite 0 / DabUnbounded 1;
   DrawMode DrawPaint 0 / DrawErase 1; DabVerdict DabRejected 0 / DabNoop 1 / DabDraw 2.
   (1) DabDraw -> glTranslatef(x, y) sonlu, |x|, |y| <= 2^32 (her Dab: tile siniri NaN/sonsuz konumu reddeder);
   (2) her Dab: rotate <-> angle_deg != 0 (glRotatef yalniz sifir olmayan acida). angle_deg = dab_angle_deg(d.angle.deg)
       (dab_xform); acinin araligi (sonlu, (-360, 360), NaN / +-inf -> 0) AYRI ispattadir: p_dab_angle_deg
       (k.dab_angle_deg) ve tam sayim tests/dab_angle (2^32 girdi, fmodf ile bit bit). Birlesik kosumda indirgeme
       zinciri 600 sn'de bitmedi (2026-12-15);
   (3) r, g, b, opaque in [0, 1] (NaN degil) -> iki yelpazenin ic/dis glColor4f bilesenleri [0, 1], NaN degil (iki kip). */
typedef R_canvas_dab_pure__x__extent dab_t;          /* Dab */
typedef R_canvas_dab_pure__layer__mode target_t;     /* MpTarget */
typedef __typeof__(S_dab_plan(*(target_t *)0, *(dab_t *)0)) plan_t;
#define UNIT01(c) ((c) >= 0.0f && (c) <= 1.0f)
static int rgba01(__typeof__(((plan_t *)0)->atslab__cmd.atslab__soft_fan.atslab__inner) c) {
  return UNIT01(c.atslab__pr) && UNIT01(c.atslab__pg) && UNIT01(c.atslab__pb) && UNIT01(c.atslab__pa);
}

void p_dab_plan_gl(void) {
  dab_t d;
  d.atslab__x = nondet_float(), d.atslab__y = nondet_float(), d.atslab__radius = nondet_float();
  d.atslab__rgb.atslab__sr = nondet_float(), d.atslab__rgb.atslab__sg = nondet_float(),
    d.atslab__rgb.atslab__sb = nondet_float();
  d.atslab__opaque = nondet_float(), d.atslab__hardness = nondet_float(), d.atslab__aspect = nondet_float();
  d.atslab__angle = nondet_float(); /* tek alanli kayit (Deg, WorldPx) C'de duz float */
  int ext = nondet_int(), mode = nondet_int(), layer = nondet_int();
  MP_ASSUME_TYPE(ext >= 0 && ext <= 1 && mode >= 0 && mode <= 1 && layer >= 0); /* DabExtent, DrawMode, LayerSlot */
  d.atslab__extent = TAG(ext);
  target_t t;
  t.atslab__layer = layer, t.atslab__ready = nondet_bool(), t.atslab__mode = TAG(mode);
  plan_t p = S_dab_plan(t, d);
  if (p.atslab__verdict == TAG(2)) {
    float x = p.atslab__cmd.atslab__xform.atslab__x, y = p.atslab__cmd.atslab__xform.atslab__y;
    MP_CHECK(f_finite(x) && f_finite(y), "DabDraw: glTranslatef konumu sonlu");
    MP_CHECK(x >= -4294967296.0f && x <= 4294967296.0f && y >= -4294967296.0f && y <= 4294967296.0f,
             "DabDraw: |x|, |y| <= 2^32");
  }
  float deg = p.atslab__cmd.atslab__xform.atslab__angle_deg;
  MP_CHECK(p.atslab__cmd.atslab__xform.atslab__rotate == (deg != 0.0f), "rotate <-> angle_deg != 0");
  if (UNIT01(d.atslab__rgb.atslab__sr) && UNIT01(d.atslab__rgb.atslab__sg) && UNIT01(d.atslab__rgb.atslab__sb) &&
      UNIT01(d.atslab__opaque)) {
    MP_CHECK(rgba01(p.atslab__cmd.atslab__hard_fan.atslab__inner) && rgba01(p.atslab__cmd.atslab__hard_fan.atslab__outer),
             "sert yelpaze glColor4f [0, 1]");
    MP_CHECK(rgba01(p.atslab__cmd.atslab__soft_fan.atslab__inner) && rgba01(p.atslab__cmd.atslab__soft_fan.atslab__outer),
             "yumusak yelpaze glColor4f [0, 1]");
  }
  MP_END();
}

/* dab_command: DabShade iki yelpazenin TEK kaynagidir (CPU arka ucu yelpaze kose renkleri yerine onu okur,
   gfx_cpu/dab_kern_pure). Her Dab (r, g, b, opaque, hardness her bit deseni), iki kip: yumusak yelpaze merkezde opaque,
   kenarda 0; sert cekirdek iki ucta opaque; renk kanallari ayni alfayla on-carpilmis; sert yaricap = yaricap * hardness.
   Karsilastirma bit bit, NaN'ler esit sayilir. */
#ifdef DAB_MODE
static int feq(float a, float b) { return f_bits(a) == f_bits(b) || (f_isnan(a) && f_isnan(b)); }
void p_dab_shade(void) {
  dab_t d;
  d.atslab__x = 0.0f, d.atslab__y = 0.0f, d.atslab__radius = nondet_float();
  d.atslab__rgb.atslab__sr = nondet_float(), d.atslab__rgb.atslab__sg = nondet_float(), d.atslab__rgb.atslab__sb = nondet_float();
  d.atslab__opaque = nondet_float(), d.atslab__hardness = nondet_float(), d.atslab__aspect = 1.0f, d.atslab__angle = 0.0f;
  d.atslab__extent = TAG(0);
  __typeof__(S_dab_command(TAG(0), d)) c = S_dab_command(TAG(DAB_MODE), d); /* 0 boya, 1 silgi (manifest -D) */
  float a = d.atslab__opaque;
  MP_CHECK(feq(c.atslab__shade.atslab__opaque, a) && feq(c.atslab__shade.atslab__hardness, d.atslab__hardness), "shade alanlari");
  MP_CHECK(feq(c.atslab__soft_fan.atslab__inner.atslab__pa, a) && c.atslab__soft_fan.atslab__outer.atslab__pa == 0.0f, "yumusak yelpaze alfasi");
  MP_CHECK(feq(c.atslab__hard_fan.atslab__inner.atslab__pa, a) && feq(c.atslab__hard_fan.atslab__outer.atslab__pa, a), "sert cekirdek alfasi");
  MP_CHECK(feq(c.atslab__hard_fan.atslab__radius, c.atslab__soft_fan.atslab__radius * d.atslab__hardness), "sert yaricap");
  MP_CHECK(c.atslab__hard == (d.atslab__hardness > 0.001f), "sert cekirdek kosulu");
  if (DAB_MODE == 0) {
    MP_CHECK(feq(c.atslab__soft_fan.atslab__inner.atslab__pr, c.atslab__shade.atslab__rgb.atslab__sr * a), "kirmizi");
    MP_CHECK(feq(c.atslab__soft_fan.atslab__inner.atslab__pg, c.atslab__shade.atslab__rgb.atslab__sg * a), "yesil");
    MP_CHECK(feq(c.atslab__soft_fan.atslab__inner.atslab__pb, c.atslab__shade.atslab__rgb.atslab__sb * a), "mavi");
  }
  MP_END();
}
#endif

/* dab_angle_deg (glRotatef acisi; Dab.angle derece): her float aci (+-inf ve NaN dahil) -> sonuc sonlu ve
   -360 < deg < 360; aci NaN ya da +-inf ise deg = 0 (dab_xform'da rotate yanlis, glRotatef cagrilmaz). Kesinlik
   (sonlu acida isaretli fmodf(|a|, 360) ile bit bit ayni) tam sayimdadir: tests/dab_angle. Tek kosu 386 sn (2026-12-15). */
void p_dab_angle_deg(void) {
  float a = nondet_float();
  float deg = L_canvas_dab_pure__dab_angle_deg(a);
  MP_CHECK(deg > -360.0f && deg < 360.0f, "angle_deg sonlu, (-360, 360)");
  if (!f_finite(a)) MP_CHECK(deg == 0.0f, "NaN / +-inf aci -> angle_deg 0 (donme yok)");
  MP_END();
}

#elif defined(MP_UNIT_VIEW)
#include "canvas_view_pure_dats.c"

/* wheel_zoom: zoom PosF ve NaN degilse (baslangic posf_lit(FL_1), tek yazici bu islev) sonuc [0.02, 50]: degismez
   tumevarimsaldir, yani her zoom degeri [0.02, 50] icindedir. NaN girdi NaN verir. */
void p_wheel_zoom(void) {
  float z = nondet_float();
  int dy = nondet_int();
  MP_ASSUME_TYPE(inv_pos(z) && dy >= -1 && dy <= 1); /* PosF, WheelStep */
  float r = L_canvas_view_pure__wheel_zoom(z, dy);
  MP_CHECK(f_isnan(z) ? f_isnan(r) : (r >= 0.02f && r <= 50.0f), "wheel_zoom: NaN degilse [0.02, 50]");
  MP_END();
}

typedef __typeof__(S_view_rect(0.0f, 0.0f, 1.0f, 0, 0)) vrect;
typedef __typeof__(S_stroke_input(0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 1.0f)) sinput;
typedef __typeof__(S_wheel_camera(0.0f, 0.0f, 1.0f, 0, 0, 0)) wcam;

static float zoom_in(void) {
  float z = nondet_float();
  MP_ASSUME_TYPE(z >= 0.02f && z <= 50.0f); /* p_wheel_zoom'un ispatladigi tumevarimsal degismez */
  return z;
}
#define CAM_MAX 1.0e30f /* SINIR (tipte degil): kamera/fare |.| <= 1e30 */
static float bounded(void) {
  float x = nondet_float();
  MP_ASSUME_TYPE(x >= -CAM_MAX && x <= CAM_MAX);
  return x;
}

/* view_rect / stroke_input / wheel_camera: zoom [0.02, 50] ve |kamera|, |fare| <= 1e30 iken sonuclar sonlu. Bolen zoom
   hic +-0 degil (her PosF icin; --float-div-by-zero-check). */
void p_view_finite(void) {
  float z = zoom_in(), cx = bounded(), cy = bounded();
  int w = nondet_int(), h = nondet_int(), mx = nondet_int(), my = nondet_int(), dy = nondet_int();
  MP_ASSUME_TYPE(w >= 0 && w <= 65535 && h >= 0 && h <= 65535);             /* ScreenExtent */
  MP_ASSUME_TYPE(mx >= -65535 && mx <= 65535 && my >= -65535 && my <= 65535); /* ScreenPos */
  MP_ASSUME_TYPE(dy >= -1 && dy <= 1);                                        /* WheelStep */
  vrect v = S_view_rect(cx, cy, z, w, h);
  MP_CHECK(f_finite(v.atslab__l) && f_finite(v.atslab__t) && f_finite(v.atslab__r) && f_finite(v.atslab__b),
           "view_rect sonlu");
  sinput si = S_stroke_input(bounded(), bounded(), nondet_float(), cx, cy, z);
  MP_CHECK(f_finite(si.atslab__wx) && f_finite(si.atslab__wy), "stroke_input sonlu");
  wcam c = S_wheel_camera(cx, cy, z, mx, my, dy);
  MP_CHECK(f_finite(c.atslab__cam_x) && f_finite(c.atslab__cam_y) && c.atslab__zoom >= 0.02f &&
               c.atslab__zoom <= 50.0f,
           "wheel_camera sonlu, zoom [0.02, 50]");
  MP_END();
}

/* view_focus: her kamera (NaN ve sonsuz dahil), zoom ve pencere boyutu icin tanimsiz donusum yok, tile koordinati aralikta;
   odak yalniz kamera sayi degilken yoktur (sonsuz kamera sinirdaki tile'a oturur). */
void p_view_focus(void) {
  wcam c;
  int w = nondet_int(), h = nondet_int(), l = nondet_int();
  MP_ASSUME_TYPE(0 <= w && w <= 65535 && 0 <= h && h <= 65535 && 0 <= l && l < 4);
  c.atslab__cam_x = nondet_float(), c.atslab__cam_y = nondet_float(), c.atslab__zoom = zoom_in();
  __typeof__(S_view_focus(0, c, 0, 0)) f = S_view_focus(l, c, w, h);
  MP_CHECK(f.atslab__known == (!f_isnan(c.atslab__cam_x) && !f_isnan(c.atslab__cam_y)), "odak yok <-> kamera NaN");
  MP_CHECK(-1048576 <= f.atslab__fx && f.atslab__fx <= 1048576 && -1048576 <= f.atslab__fy && f.atslab__fy <= 1048576, "TileCoord");
  MP_CHECK(!f.atslab__known || f.atslab__l == l, "katman");
  MP_END();
}
#elif defined(MP_UNIT_MARK)
#include "canvas_mark_pure_dats.c"

/* Isaret satiri: ekleme yalniz kendi bitini degistirir, silinmis satirda hicbir blok alinmis gorunmez. */
void p_mark_row(void) {
  unsigned w = nondet_uint();
  int b = nondet_int(), c = nondet_int();
  MP_ASSUME_TYPE(0 <= b && b < 16 && 0 <= c && c < 16);
  MP_CHECK(mark_row_has(mark_row_add(w, b), c) == (b == c || mark_row_has(w, c)), "ekle: yalniz kendi biti");
  MP_CHECK(!mark_row_has(0u, c), "silinmis satir bos");
  MP_END();
}
#elif defined(MP_UNIT_HIST)
#include "canvas_history_pure_dats.c"

/* Vurus araligi: her halka boyu (1..64 parca), baslangic ve sayi icin stroke_holds(s) <-> s, first'ten sonraki count
   yuvadan biridir (her k icin (first + k) mod cap tutulur; tutulan her s'nin sirasi count'tan kucuktur). */
void p_stroke_holds(void) {
  int ck = nondet_int(), first = nondet_int(), count = nondet_int(), s = nondet_int(), k = nondet_int();
  MP_ASSUME_TYPE(1 <= ck && ck <= 64);
  int cap = ck * 256;
  MP_ASSUME_TYPE(0 <= first && first < cap && 0 <= count && count <= 16384 && 0 <= s && s < cap && 0 <= k && k < cap);
  int at = first + k < cap ? first + k : first + k - cap;
  MP_CHECK(!(at == s) || (_Bool)stroke_holds(cap, first, count, s) == (k < count), "tutulur <-> sirasi count'tan kucuk");
  MP_END();
}
#elif defined(MP_UNIT_STROKE)
#include "canvas_stroke_pure_dats.c"

/* sqrt sozlesmesi: sys/fmath.dats fm_sqrtf -> __builtin_sqrtf (tek vsqrtss); sonucu herhangi bir float (en kotu durum,
   NaN/inf dahil); adim sayisi her sonuc icin tanimli. CBMC'de yerlesigin govdesi yoktur: burada verilir. */
float __builtin_sqrtf(float x) { (void)x; return nondet_float(); }

typedef __typeof__(S_stroke_window_empty().atslab__p0) spoint; /* StrokePoint */
typedef __typeof__(L_canvas_stroke_pure__calc_step_count(0.0f, S_stroke_window_empty().atslab__p0,
                                                         S_stroke_window_empty().atslab__p0)) stepc;

static spoint any_point(void) {
  spoint p;
  p.atslab__x = nondet_float(), p.atslab__y = nondet_float();
  p.atslab__pressure = nondet_float(), p.atslab__time = nondet_double();
  return p;
}

/* calc_step_count: her dt ve nokta icin (libm sonucu ne olursa olsun) UB yok; adim [1, 100] (tipte StepCount, burada
   C'de); bolenler posf_lit / posf_of_pos hic +-0 degil. */
void p_step_count(void) {
  stepc r = L_canvas_stroke_pure__calc_step_count(nondet_float(), any_point(), any_point());
  MP_CHECK(r.atslab__0 >= 1 && r.atslab__0 <= 100, "adim sayisi [1, 100]");
  MP_END();
}

/* spline_t(i, steps) = i / steps: steps in [1, 100] (tip), i = steps -> tam 1.0f, i = 0 -> +0. */
void p_spline_t(void) {
  int st = nondet_int(), i = nondet_int();
  MP_ASSUME_TYPE(st >= 1 && st <= 100 && i >= 0 && i <= st);
  float t = L_canvas_stroke_pure__spline_t(i, st);
  MP_CHECK(t >= 0.0f && t <= 1.0f, "spline_t in [0, 1]");
  MP_CHECK(i != st || t == 1.0f, "spline_t(steps, steps) == 1");
  MP_CHECK(i != 0 || f_bits(t) == 0u, "spline_t(0, steps) == +0");
  MP_END();
}

#define V_MAX 1.0e30f /* SINIR (tipte degil): |koordinat| <= 1e30 (ara katsayilar tasmasin) */
static float vcoord(void) {
  float x = nondet_float();
  MP_ASSUME_TYPE(x >= -V_MAX && x <= V_MAX);
  return x;
}

/* Catmull-Rom uc noktalari: t = 0 -> p1 (deger olarak; -0/+0 esit, tam). */
void p_catmull_t0(void) {
  float v0 = vcoord(), v1 = vcoord(), v2 = vcoord(), v3 = vcoord();
  float r = L_canvas_stroke_pure__catmull(0.0f, 0.0f, 0.0f, v0, v1, v2, v3);
  MP_CHECK(r == v1, "catmull(t=0) == v1");
  MP_END();
}
/* t = 1 -> p2. GUCLU ozellik catmull(1) == v2 YANLIS: karsi ornek v0 = v1 = v2 = v3 = -1.9999999 (0xBFFFFFFF). Bir
   ara (v2'ye gore ulp) sinir da YANLIS: v0 = v1 = v3 = -2.0 (0xBFFFFFFF), v2 = -0 -> sonuc -1.192093e-7 (ulp(v2) = 2^-149;
   iptal yuzunden hata komsu degerlerin buyuklugundedir). ADAY (ISPATLANMADI, BEKLIYOR) ozellik, |v| <= 1e30 iken:
   |catmull(1) - v2| <= K * ulp(M), M = max(|v0|, |v1|, |v2|, |v3|), NaN degil; K = MP_CATMULL_K. */
#ifndef MP_CATMULL_K
#define MP_CATMULL_K 32 /* BEKLIYOR: K <= 13 YANLIS (karsi ornek v0=-0x1.9ae97cp+0, v1=-0x1.d0485cp+5, v2=0x1.fbaa6cp+5,
  v3=-0x1.70cbcep+2: |r-v2| = 14 ulp(M)); kagit-kalem ust sinir ~21 ulp(M); K=32 (ve 64) tum cozucu/alan bolme denemelerinde zaman asimi */
#endif
static float fabs_f(float x) { return x < 0.0f ? -x : x; }
void p_catmull_t1(void) {
  float v0 = vcoord(), v1 = vcoord(), v2 = vcoord(), v3 = vcoord();
  float r = L_canvas_stroke_pure__catmull(1.0f, 1.0f, 1.0f, v0, v1, v2, v3);
  float M = fabs_f(v0);
  if (fabs_f(v1) > M) M = fabs_f(v1);
  if (fabs_f(v2) > M) M = fabs_f(v2);
  if (fabs_f(v3) > M) M = fabs_f(v3);
  MP_CHECK(!f_isnan(r) && fabs_f(r - v2) <= (float)MP_CATMULL_K * f_ulp(M), "|catmull(t=1) - v2| <= K ulp(M)");
  MP_END();
}
/* t = 1, kaba ama gercek sinir (K ulp(M) bitmiyor): sonuc sonlu ve |catmull(1) - v2| <= 64 M. */
void p_catmull_t1_coarse(void) {
  float v0 = vcoord(), v1 = vcoord(), v2 = vcoord(), v3 = vcoord();
  float r = L_canvas_stroke_pure__catmull(1.0f, 1.0f, 1.0f, v0, v1, v2, v3);
  float M = fabs_f(v0);
  if (fabs_f(v1) > M) M = fabs_f(v1);
  if (fabs_f(v2) > M) M = fabs_f(v2);
  if (fabs_f(v3) > M) M = fabs_f(v3);
  MP_CHECK(f_finite(r) && fabs_f(r - v2) <= 64.0f * M, "catmull(t=1) sonlu, |catmull(1) - v2| <= 64 M");
  MP_END();
}
#elif defined(MP_UNIT_TILE)
#include "canvas_tile_pure_dats.c"
#define TCM 1048576 /* TILE_COORD_MAX (canvas/layer_box.sats) */

typedef __typeof__(S_tile_frame(0, 0)) tframe;
typedef __typeof__(S_tile_ortho_of(0, 0)) tortho;
typedef __typeof__(L_canvas_tile_pure__tile_rect(0, 0)) tquad;

static int nondet_tc(void) {
  int t = nondet_int();
  __CPROVER_assume(t >= -TCM && t <= TCM);
  return t;
}

/* Tile cercevesi duzlemi bolusturur (T3): her tile koordinati icin ox = tx*1024, oy = ty*1024 + 1024 KESIN (double ile
   karsilastirma); komsu tile'larin cerceveleri tam 1024 farklidir (bosluk/ortusme yok). Her sonlu dunya noktasi (|.|
   <= TCM * 1024) tam bir tile'in yari acik dunya dikdortgenine duser: t = floor(v / 1024) (double, kesin) icin
   ox <= wx < ox + 1024 ve oy - 1024 <= wy < oy; dab_pure tile_of(v, 0) = floor(v / 1024) (k.tile_coord_of) ile bu,
   dab'in yazdigi tile'in cercevesinin dab noktasini icerdigi anlamina gelir. */
void p_tile_partition(void) {
  int tx = nondet_tc(), ty = nondet_tc();
  tframe f = S_tile_frame(tx, ty);
  MP_CHECK((double)f.atslab__ox == (double)tx * 1024.0, "ox = tx*1024 kesin");
  MP_CHECK((double)f.atslab__oy == (double)ty * 1024.0 + 1024.0, "oy = ty*1024 + 1024 kesin");
  if (tx < TCM) {
    tframe g = S_tile_frame(tx + 1, ty);
    MP_CHECK(g.atslab__ox == f.atslab__ox + 1024.0f && g.atslab__oy == f.atslab__oy, "x komsusu tam 1024 sonra");
  }
  if (ty < TCM) {
    tframe g = S_tile_frame(tx, ty + 1);
    MP_CHECK(g.atslab__oy == f.atslab__oy + 1024.0f && g.atslab__ox == f.atslab__ox, "y komsusu tam 1024 sonra");
  }
  {
    float wx = nondet_float(), wy = nondet_float();
    __CPROVER_assume(wx >= -(float)TCM * 1024.0f && wx <= (float)TCM * 1024.0f);
    __CPROVER_assume(wy >= -(float)TCM * 1024.0f && wy <= (float)TCM * 1024.0f);
    double fx = floor((double)wx / 1024.0), fy = floor((double)wy / 1024.0);
    if (fx <= (double)TCM && fy <= (double)TCM) {
      tframe h = S_tile_frame((int)fx, (int)fy);
      MP_CHECK((double)h.atslab__ox <= (double)wx && (double)wx < (double)h.atslab__ox + 1024.0, "wx tile'in x araliginda");
      MP_CHECK((double)h.atslab__oy - 1024.0 <= (double)wy && (double)wy < (double)h.atslab__oy, "wy tile'in y araliginda");
    }
  }
  MP_END();
}

/* Tek donusum (T3): tile ortografisi (FBO'ya cizerken dunya -> FBO), tile dortgeni ve doku koordinatlari ayni tile_frame /
   world_to_fbo / fbo_to_tex'ten gelir. Her tile icin: ortografi (sol, sag, alt, ust) = (ox, ox + 1024, oy, oy - 1024)
   KESIN, yani glOrtho'nun FBO pikseli (wx - sol, wy'nin alt'tan uzakligi) world_to_fbo'nun (wx - ox, oy - wy) aynisidir
   (genislik ve yukseklik tam 1024: olcek 1); dortgen (x0, y0, x1, y1) = (ox, oy - 1024, ox + 1024, oy) ve kose doku
   koordinatlari tex0 = (0, 1), tex1 = (1, 0) KESIN; komsu dortgenlerin ortak kenari bit bit ayni. Tile'in kapali dunya
   dikdortgenindeki her nokta icin world_to_fbo [0, 1024]^2'de (tile disina yazan FBO pikseli yok). */
void p_tile_fbo_frame(void) {
  int tx = nondet_tc(), ty = nondet_tc();
  tframe f = S_tile_frame(tx, ty);
  tortho o = S_tile_ortho_of(tx, ty);
  tquad q = L_canvas_tile_pure__tile_rect(tx, ty);
  MP_CHECK(o.atslab__left == (double)f.atslab__ox && o.atslab__right == (double)f.atslab__ox + 1024.0, "ortho x kesin");
  MP_CHECK(o.atslab__bottom == (double)f.atslab__oy && o.atslab__top == (double)f.atslab__oy - 1024.0, "ortho y kesin");
  MP_CHECK(q.atslab__x0 == f.atslab__ox && q.atslab__x1 == f.atslab__ox + 1024.0f, "dortgen x");
  MP_CHECK(q.atslab__y0 == f.atslab__oy - 1024.0f && q.atslab__y1 == f.atslab__oy, "dortgen y");
  MP_CHECK(q.atslab__tex0.atslab__ts == 0.0f && q.atslab__tex0.atslab__tt == 1.0f, "tex0 = (0, 1)");
  MP_CHECK(q.atslab__tex1.atslab__ts == 1.0f && q.atslab__tex1.atslab__tt == 0.0f, "tex1 = (1, 0)");
  if (tx < TCM) {
    tquad r = L_canvas_tile_pure__tile_rect(tx + 1, ty);
    MP_CHECK(r.atslab__x0 == q.atslab__x1, "x ortak kenar bit bit");
  }
  if (ty < TCM) {
    tquad r = L_canvas_tile_pure__tile_rect(tx, ty + 1);
    MP_CHECK(r.atslab__y0 == q.atslab__y1, "y ortak kenar bit bit");
  }
  {
    float wx = nondet_float(), wy = nondet_float();
    __CPROVER_assume(wx >= q.atslab__x0 && wx <= q.atslab__x1 && wy >= q.atslab__y0 && wy <= q.atslab__y1);
    R_canvas_tile_pure__wx__wy p;
    p.atslab__wx = wx;
    p.atslab__wy = wy;
    __typeof__(S_world_to_fbo(f, p)) w = S_world_to_fbo(f, p);
    MP_CHECK(w.atslab__fx >= 0.0f && w.atslab__fx <= 1024.0f, "fx in [0, 1024]");
    MP_CHECK(w.atslab__fy >= 0.0f && w.atslab__fy <= 1024.0f, "fy in [0, 1024]");
  }
  MP_END();
}
#endif
