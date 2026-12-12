/* tests/proofs/kern_canvas.c: src/canvas/{dab_pure,view_pure,stroke_pure,preview_pure}.dats saf cekirdekleri (uretilen C).
   Ayni TU'ya tek uretilen birim girer: MP_UNIT_DAB / MP_UNIT_VIEW / MP_UNIT_STROKE / MP_UNIT_PREVIEW (manifest -D). */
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

#elif defined(MP_UNIT_STROKE)
#include "canvas_stroke_pure_dats.c"

/* libm sozlesmeleri: sqrtf/powf sonucu herhangi bir float (en kotu durum); adim sayisi her sonuc icin tanimli. */
float powf(float x, float y) { (void)x, (void)y; return nondet_float(); }
float sqrtf(float x) { (void)x; return nondet_float(); }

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

#elif defined(MP_UNIT_PREVIEW)
#include "canvas_preview_pure_dats.c"

/* slot_of(hd, i): halka dizi yuvasi (head + i) mod PREVIEW_CAP; hd [0, 255], i [0, 512] (PvIx, natLte(2 * PREVIEW_CAP)):
   sonuc dizi indeksi olarak sinir icindedir ([0, 255]) ve tam modul degeridir. */
void p_pv_slot_of(void) {
  int hd = nondet_int(), i = nondet_int();
  MP_ASSUME_TYPE(hd >= 0 && hd < 256 && i >= 0 && i <= 512);
  int r = L_canvas_preview_pure__slot_of(hd, i);
  MP_CHECK(r >= 0 && r < 256, "slot_of dizi indeksi [0, 255]");
  MP_CHECK(r == (hd + i) % 256, "slot_of == (head + i) mod 256");
  MP_END();
}

/* preview_fan_vertex(cx, cy, r, v): v [0, 13] (natLte(PREVIEW_FAN + 1)); yigin cember tablosu her v icin sinir icinde
   indekslenir (CBMC --bounds-check), merkez v = 0'da girdinin kendisidir ve sonlu girdide (|.| <= 1e30) kose sonludur. */
typedef __typeof__(S_preview_fan_vertex(0.0f, 0.0f, 0.0f, 0)) fanv;
void p_pv_fan_vertex(void) {
  float cx = nondet_float(), cy = nondet_float(), r = nondet_float();
  int v = nondet_int();
  MP_ASSUME_TYPE(v >= 0 && v <= 13);
  MP_ASSUME_EXTERNAL(f_finite(cx) && f_finite(cy) && f_finite(r) && cx <= 1e30f && cx >= -1e30f && cy <= 1e30f &&
                     cy >= -1e30f && r <= 1e30f && r >= -1e30f);
  fanv f = S_preview_fan_vertex(cx, cy, r, v);
  MP_CHECK(v != 0 || (f_bits(f.atslab__0) == f_bits(cx) && f_bits(f.atslab__1) == f_bits(cy)), "v = 0: merkez");
  MP_CHECK(f_finite(f.atslab__0) && f_finite(f.atslab__1), "kose sonlu");
  MP_END();
}
#endif
