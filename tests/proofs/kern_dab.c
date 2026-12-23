/* tests/proofs/kern_dab.c: motorun dab ureticisi (src/draw_engine/brush.dats; uretilen C). Dab kaydinin opaklik ve sertlik
   alanlari dab_of'ta tek kaynaktan gelir: `opaque = compute_opaque_final(b, bs)`, `hardness = dab_shape(b, radius,
   bs).hardness` (dab_of baska islem yapmadan kopyalar; brush.dats dab_of). Kosum bu iki gercek ureticiyi GERCEK
   BrushRec ile cagirir: kayit tipi uretilen C'den (gen_names.py R_ makrosu), durum/taban/hesaplanmis ayar dizileri
   (g_state ST_SLOTS, g_base ve g_val BV_SLOTS float) ilk deger verilmemis yerel dizilerdir, yani her yuva her bit
   deseni (NaN, +-inf dahil). Firca yuvasi b her BIx ([0, BRUSH_CAP)). Okunan yuvalar gercek erisicilerle (val_of /
   base_of / st_get) okunur; bv_slot/st_slot indeks aritmetigi kosumda yazilmaz.
   Ozellik iki katmanlidir:
     (a) her durum: sonuc UnitF ([0, 1] ya da NaN) — tip degismezinin uretilen C'de gecerliligi;
     (b) alan D (ureticinin okudugu her float sonlu; motorun tanim kumesi, tipte degil [SINIR]): NaN yok.
   Kurucu etiketleri (datatype bildirim sirasi; setting_id.sats / state_id.sats, ix ile ayni): */
#include "proof.h"
#include "draw_engine_brush_dats.c"

#define BRUSH_CAP_C 8
#define BV_N_C 65 /* MINEPAINT_BRUSH_SETTINGS_COUNT */
#define ST_N_C 44
#define SET_OPAQUE 0
#define SET_OPAQUE_MULTIPLY 1
#define SET_OPAQUE_LINEARIZE 2
#define SET_HARDNESS 4
#define SET_ANTI_ALIASING 6
#define ST_DABS_PER_BASIC_RADIUS 40
#define ST_DABS_PER_ACTUAL_RADIUS 41

typedef R_draw_engine_brush__g_reset__g_rngs brush_rec; /* BrushRec */
typedef __typeof__(L_draw_engine_brush__dab_shape(0, 1.0f, 0)) dab_shape_t;

/* Gercek BrushRec: uc float dizisi belirlenimsiz (yerel, ilk degersiz); dab ureticileri g_reset/g_radius/g_maps/g_rngs
   okumaz (NULL birakilir: okunsaydi --pointer-check BASARISIZ derdi). */
#define BRUSH_REC(bs, st, base, val)                                                                                 \
  float st[BRUSH_CAP_C * ST_N_C], base[BRUSH_CAP_C * BV_N_C], val[BRUSH_CAP_C * BV_N_C];                            \
  brush_rec bs;                                                                                                     \
  memset(&bs, 0, sizeof bs);                                                                                        \
  bs.atslab__g_state = st;                                                                                          \
  bs.atslab__g_base = base;                                                                                         \
  bs.atslab__g_val = val

static int brush_ix(void) {
  int b = nondet_int();
  MP_ASSUME_TYPE(b >= 0 && b < BRUSH_CAP_C); /* BIx */
  return b;
}
#define VAL(b, k) L_draw_engine_brush__val_of((b), TAG(k), &bs)
#define BASE(b, k) L_draw_engine_brush__base_of((b), TAG(k), &bs)
#define ST(b, k) L_draw_engine_brush__st_get((b), TAG(k), &bs)

/* compute_opaque_final (Dab.opaque -> glColor4f alfa ve on-carpilmis renk carpani):
   (a) her durum: UnitF;
   (b) D (opaque, opaque_multiply, opaque_linearize, dabs_per_actual/basic_radius sonlu) ve linearize <= 0.001
       (dogrusallastirma kapali kol): NaN yok. */
void p_dab_opaque(void) {
  BRUSH_REC(bs, st, base, val);
  int b = brush_ix();
  float op = L_draw_engine_brush__compute_opaque_final(b, &bs);
  MP_CHECK(inv_unit(op), "opaque UnitF (her durum)");
  int dom = f_finite(VAL(b, SET_OPAQUE)) && f_finite(VAL(b, SET_OPAQUE_MULTIPLY)) &&
            f_finite(BASE(b, SET_OPAQUE_LINEARIZE)) && f_finite(ST(b, ST_DABS_PER_ACTUAL_RADIUS)) &&
            f_finite(ST(b, ST_DABS_PER_BASIC_RADIUS));
  if (dom && BASE(b, SET_OPAQUE_LINEARIZE) <= 0.001f) MP_CHECK(!f_isnan(op), "D, linearize <= 0.001: opaque NaN degil");
  MP_END();
}

/* compute_opaque_final, dogrusallastirma acik kol (linearize > 0.001; katalogdaki cogu firca): D altinda NaN yok.
   Kol: 1 - powf_unit(1 - alpha, 1 / dpp); argumanlarin NaN'sizligi D'den gelir, sonucunki powf_unit genel kolunun
   (0 < b, e < 1) NaN'sizligina dayanir (fmath.powf_unit [SINIR]). Bu satir o zinciri uctan uca CBMC'ye verir. */
void p_dab_opaque_lin(void) {
  BRUSH_REC(bs, st, base, val);
  int b = brush_ix();
  MP_ASSUME_TYPE(f_finite(VAL(b, SET_OPAQUE)) && f_finite(VAL(b, SET_OPAQUE_MULTIPLY)) &&
                 f_finite(BASE(b, SET_OPAQUE_LINEARIZE)) && f_finite(ST(b, ST_DABS_PER_ACTUAL_RADIUS)) &&
                 f_finite(ST(b, ST_DABS_PER_BASIC_RADIUS)) && BASE(b, SET_OPAQUE_LINEARIZE) > 0.001f); /* D [SINIR] */
  float op = L_draw_engine_brush__compute_opaque_final(b, &bs);
  MP_CHECK(op >= 0.0f && op <= 1.0f, "D, linearize > 0.001: opaque [0, 1], NaN degil");
  MP_END();
}

/* dab_shape (Dab.hardness ve yaricap sinifi; sertlik dab_command'da sert cekirdek yaricap carpani ve `hard` bayragi):
   radius her PosF (tip degismezi: > 0 ya da NaN; uretici step_radius = clamp_radius(fm_expf(.)), k.clamp_radius).
   (a) her durum: hardness UnitF; DabFinite iken yaricap > 0 ya da NaN.
   (b) D (hardness, anti_aliasing sonlu) ve radius NaN degil: hardness NaN degil, DabFinite yaricapi NaN degil. radius'un
       NaN'sizligi D'de radius_logarithmic sonlu iken k.clamp_radius (yalniz NaN girdi NaN verir) ve fm_expf tam
       sayimindan (tests/fmath exhaustive: NaN olmayan girdi NaN vermez) gelir. */
void p_dab_hardness(void) {
  BRUSH_REC(bs, st, base, val);
  int b = brush_ix();
  float r = nondet_float();
  MP_ASSUME_TYPE(inv_pos(r)); /* PosF */
  dab_shape_t s = L_draw_engine_brush__dab_shape(b, r, &bs);
  MP_CHECK(s.atslab__extent == TAG(0) || s.atslab__extent == TAG(1), "extent DabFinite (0) ya da DabUnbounded (1)");
  MP_CHECK(inv_unit(s.atslab__hardness), "hardness UnitF (her durum)");
  if (s.atslab__extent == TAG(0)) MP_CHECK(inv_pos(s.atslab__radius), "DabFinite: yaricap > 0 ya da NaN");
  int dom = f_finite(VAL(b, SET_HARDNESS)) && f_finite(VAL(b, SET_ANTI_ALIASING)) && !f_isnan(r);
  if (dom) {
    MP_CHECK(!f_isnan(s.atslab__hardness), "D: hardness NaN degil");
    if (s.atslab__extent == TAG(0)) MP_CHECK(!f_isnan(s.atslab__radius), "D: DabFinite yaricap NaN degil");
  }
  MP_END();
}
