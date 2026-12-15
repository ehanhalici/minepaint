/* tests/refdiff/refdiff.c
 * Referans fark testi (tests/refdiff/run.sh derler, kosar ve tests/refdiff/expected.txt ile karsilastirir).
 *
 * Ayni surecte iki motor kosar: bizim saf motorumuz (draw_engine + brushes + sys birimleri, tests/engine ile ayni
 * birim listesi) ve gercek libmypaint 1.6.1 (MyPaintBrush + dab'lari kaydeden bir MyPaintSurface2). Her girdi ornegi
 * (x, y, basinc, dtime, zoom) IKI motora da verilir; ornegin dab dizileri alan alan bit duzeyinde karsilastirilir.
 *
 * Girdilerin hizalanmasi:
 *  - Firca ayarlari: katalog birimleri (src/brushes) bizim motora draw_engine_brush_set_base_value / set_mapping_n /
 *    set_mapping_point / prepare_load cagrilariyla yazar. Baglayici bu dort simgeyi -Wl,--wrap ile __wrap_* islevlerine
 *    yonlendirir: her cagri once gercek islevi (__real_*) cagirir, sonra AYNI degeri libmypaint fircasina yazar. Ayar
 *    kimligi cname ile eslenir (bizim tablo: draw_engine/brushsettings_fill.hats; run.sh refdiff_ids.h olarak uretir;
 *    libmypaint: mypaint_brush_setting_from_cname), girdi kimligi ATS kurucu adi -> libmypaint cname tablosuyla
 *    (input_id.sats sirasi run.sh'tan gelir). Sifirlama (prepare_load ve fircanin ilk kurulumu) her iki tarafta BIZIM
 *    varsayilanlarimizla yapilir (minepaint_brush_setting_def): libmypaint'in kendi varsayilanlari farkliysa bu bir
 *    dab farki degil tablo farkidir ve `defaults` satiri olarak yazilir. Baslangic fircasi (brush.dats
 *    apply_startup) libmypaint'e asagidaki ref_apply_startup ile yazilir; kurulumdan sonra 65 ayarin taban degeri iki
 *    tarafta bit bit esit olmali (denetlenir).
 *  - Vurus betigi: tests/engine/engine_trace.c senaryosunun orneklerinin aynisi (baslangic fircasi + 7 grubun ilk 4
 *    fircasi; ayni stroke/edge ornekleri), uc farkla: her firca TAZE kurulur (yeni arena + yeni MyPaintBrush;
 *    katalog fircasi baslangic fircasinin uzerine yuklenir), her bolum (segment) bir capayla baslar (asagida) ve
 *    edge'in NaN ornekleri 1e6'dan sonra degil yakin bir capadan sonra gelir (e1n; libmypaint NaN koordinati (0, 0)
 *    yapar ve 1e6'dan 0'a milyonlarca dab cizerdi). libmypaint'e mypaint_brush_stroke_to_2 (durum tabanli dab sayimi;
 *    bizim calc_dab_rates ve opaque_linearized durumu okur) ile xtilt = ytilt = 0, viewrotation = 0,
 *    barrel_rotation = 0 verilir. Bizim tarafta hareket basina 65536 dab tavani kabuktaki gibi uygulanir (senaryo
 *    tavana ulasmaz: total truncated=0; libmypaint'te tavan yoktur, ref_overflow kayit tamponu tasmasidir).
 *  - Capa (anchor): bolumun ilk noktasinda iki yeniden baslatma (dtime 6) ve bir oturtma ornegi (dtime 1e-30); bizim
 *    motorda etkisizdir. libmypaint'te iki bilinen yeniden baslatma farkini kapatir (ayrinti: anchor()). Capasiz tek
 *    bolum (startup/s200raw) bu iki farki belgeler.
 *  - Bizim dab acisi ham ayar degeridir; libmypaint mod_arith(aci + 180, 180) - 180 ile [-180, 0) araligina tasir
 *    (elips 180 periyotlu: ayni sekil). Karsilastirmadan once bizim aciya AYNI donusum uygulanir (norm_angle).
 *    libmypaint en-boy oranini ham verir (yuzey 1'e kirpar); bizim motor 1'e kirpar: referansa ayni kirpma uygulanir.
 *    Sinirsiz dab (DabUnbounded) yaricapi +inf olarak karsilastirilir (libmypaint ifadesi min_fadeout / 0 = +inf;
 *    bitler esittir).
 *  - Uc kip (mode): ref = fircalar oldugu gibi ve glibc libm (gercek libmypaint); neu = fircanin feat ogeleri (bizim
 *    motorun uygulamadigi ayarlar/girdiler ve uretec kullanan ayarlar) IKI motorda notrlenmis, glibc libm; ncr = neu +
 *    libmypaint'in expf/logf/powf cagrilari bizim islevlerimize (expf/logf dogru yuvarlanmis, powf sadik powf_unit)
 *    yonlendirilmis (ELF araya girme).
 *    neu bizim uyguladigimiz alt kumeyi butun fircalarda karsilastirir; neu ile ncr farki libm kaynaklidir.
 *
 * Cikti (argv[1] dosyasi; libmypaint stdout'a uyari basar, run.sh stdout'u ayri tutar):
 *   seg <kip>:<firca>/<bolum> ours=<n> ref=<m> same=<k> status=<exact|ulp|diverge> maxulp=<U>
 *       first=<ornek>:<dab>:<alan> u=<alan:ulp/mutlak,..> feat=<..>
 *   defaults <cname> ours=<%a> ref=<%a>   libmypaint 1.6.1 varsayilani bizimkinden farkli (tablo farki)
 *   missing <cname>                       bizim ayar 1.6.1'de yok (softness; motorumuz da okumaz)
 *   total ours=<n> ref=<m> same=<k> segs=<s> truncated=<t> ref_overflow=<o>
 * status: exact = her ornekte dab sayisi esit ve her dab bit bit esit; ulp = sayilar esit, en az bir alan farkli
 * (maxulp en buyuk ulp farki); diverge = en az bir ornekte dab sayisi farkli (first o ornek, alan `count`; maxulp 0).
 * first: bolumdeki ilk fark (ornek indeksi capa orneklerini sayar). feat: bkz. compute_features.
 * Inceleme (kapi kullanmaz): REFDIFF_DUMP=<seg adi> o bolumun orneklerini ve ilk 8 dab ciftini, fircanin varsayilan
 * disi ayarlarini stderr'e yazar; REFDIFF_EXTRA=<ogeler> neu/ncr kiplerinde ek notrleme (neutralize()).
 */
#include <dlfcn.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <mypaint-brush.h>
#include <mypaint-surface.h>

/* ATS kayitlarinin C karsiliklari (tests/engine/engine_trace.c ile ayni). */
typedef struct {
  float x, y, radius, r, g, b, opaque, hardness, aspect, angle;
  void *extent;
} Dab;
#define DAB_UNBOUNDED ((void *)1)
typedef struct {
  float target_x, target_y, pressure, viewzoom;
  double dtime_left;
  float dabs_moved, dabs_todo;
  void *step; /* StepTime: (void *)0 = StepReal, (void *)1 = StepSynthetic */
} Motion;
#define STEP_REAL ((void *)0)
typedef struct {
  Dab dab;
  Motion next;
} Step;

void *brush_arena_new(void);
void brush_arena_free(void *ba);
int minepaint_brush_new(void *ba);
void minepaint_brush_apply_startup(int b, void *ba);
void minepaint_brush_reset(int b, void *ba);
float minepaint_brush_get_base_value(int b, void *id, void *ba);
void catalog_apply_brush(int b, void *g, int i, void *ba);
const char *brush_name(void *g, int i);
void *minepaint_brush_stroke_kind(int b, double dtime, void *ba);
void minepaint_brush_restart(int b, float x, float y, float pressure, void *ba);
Motion minepaint_brush_motion_begin(int b, float x, float y, float pressure, double dtime, float viewzoom, void *step, void *ba);
int minepaint_brush_motion_pending(Motion m);
Step minepaint_brush_motion_step(int b, Motion m, void *ba);
void minepaint_brush_motion_finish(int b, Motion m, void *ba);
float minepaint_brush_setting_def(int i);
int setting_ix(void *id);
void *setting_at(int k);
int input_ix(void *id);

#define STROKE_RESTART ((void *)0)
#define MAX_DABS_PER_MOTION 65536
#define REF_CAP (1 << 18)

#define DL(n) void n(void);
#include "engine_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "engine_dl.h"
#undef DL

/* Bizim ayar/girdi siralamamiz (run.sh: brushsettings_fill.hats cname'leri, input_id.sats kurucu adlari). */
static const char *our_set_cname[] = {
#define SET(c) c,
#define INP(c)
#include "refdiff_ids.h"
#undef SET
#undef INP
};
static const char *our_inp_ctor[] = {
#define SET(c)
#define INP(c) c,
#include "refdiff_ids.h"
#undef SET
#undef INP
};
#define N_SET ((int)(sizeof our_set_cname / sizeof our_set_cname[0]))
#define N_INP ((int)(sizeof our_inp_ctor / sizeof our_inp_ctor[0]))

/* ATS kurucu adi -> libmypaint girdi cname'i (ad eslemesi; sira input_id.sats'tan gelir). */
static const char *const inp_pairs[][2] = {
    {"InPressure", "pressure"},           {"InRandom", "random"},
    {"InStroke", "stroke"},               {"InDirection", "direction"},
    {"InTiltDeclination", "tilt_declination"}, {"InTiltAscension", "tilt_ascension"},
    {"InSpeed1", "speed1"},               {"InSpeed2", "speed2"},
    {"InCustom", "custom"},               {"InDirectionAngle", "direction_angle"},
    {"InAttackAngle", "attack_angle"},    {"InTiltDeclinationX", "tilt_declinationx"},
    {"InTiltDeclinationY", "tilt_declinationy"}, {"InGridmapX", "gridmap_x"},
    {"InGridmapY", "gridmap_y"},          {"InViewzoom", "viewzoom"},
    {"InBrushRadius", "brush_radius"},    {"InBarrelRotation", "barrel_rotation"},
};

static int set_map[64 + 8];   /* bizim ayar ix -> libmypaint ayar (-1: 1.6.1'de yok) */
static int inp_map[32];       /* bizim girdi ix -> libmypaint girdi */
static int unsupported_used;  /* 1.6.1'de olmayan ayar (softness) varsayilan disi yazildi mi (firca basina) */

static MyPaintBrush *ref;     /* aynalanan libmypaint fircasi (yuklemede gecerli) */

/* libmypaint fircasini bizim varsayilanlarimiza getirir (renk 34..36 keep_color iken korunur): prepare_load ve
   brush_create/apply_startup'taki reset_settings'in esi. */
static void ref_reset_settings(int keep_color) {
  int i, j;
  for (i = 0; i < N_SET; i++) {
    if (keep_color && (i == 34 || i == 35 || i == 36)) continue;
    if (set_map[i] < 0) continue;
    mypaint_brush_set_base_value(ref, (MyPaintBrushSetting)set_map[i], minepaint_brush_setting_def(i));
    for (j = 0; j < MYPAINT_BRUSH_INPUTS_COUNT; j++)
      mypaint_brush_set_mapping_n(ref, (MyPaintBrushSetting)set_map[i], (MyPaintBrushInput)j, 0);
  }
}

void __real_draw_engine_brush_set_base_value(int b, void *id, float v, void *ba);
void __real_draw_engine_brush_set_mapping_n(int b, void *s, void *in, int n, void *ba);
void __real_draw_engine_brush_set_mapping_point(int b, void *s, void *in, int k, float x, float y, void *ba);
void __real_draw_engine_brush_prepare_load(int b, void *ba);

void __wrap_draw_engine_brush_set_base_value(int b, void *id, float v, void *ba) {
  int i = setting_ix(id);
  __real_draw_engine_brush_set_base_value(b, id, v, ba);
  if (set_map[i] < 0) {
    if (v != minepaint_brush_setting_def(i)) unsupported_used = 1;
    return;
  }
  mypaint_brush_set_base_value(ref, (MyPaintBrushSetting)set_map[i], v);
}

void __wrap_draw_engine_brush_set_mapping_n(int b, void *s, void *in, int n, void *ba) {
  int i = setting_ix(s);
  __real_draw_engine_brush_set_mapping_n(b, s, in, n, ba);
  if (set_map[i] < 0) {
    if (n != 0) unsupported_used = 1;
    return;
  }
  mypaint_brush_set_mapping_n(ref, (MyPaintBrushSetting)set_map[i], (MyPaintBrushInput)inp_map[input_ix(in)], n);
}

void __wrap_draw_engine_brush_set_mapping_point(int b, void *s, void *in, int k, float x, float y, void *ba) {
  int i = setting_ix(s);
  __real_draw_engine_brush_set_mapping_point(b, s, in, k, x, y, ba);
  if (set_map[i] < 0) return;
  mypaint_brush_set_mapping_point(ref, (MyPaintBrushSetting)set_map[i], (MyPaintBrushInput)inp_map[input_ix(in)], k, x,
                                  y);
}

void __wrap_draw_engine_brush_prepare_load(int b, void *ba) {
  __real_draw_engine_brush_prepare_load(b, ba);
  ref_reset_settings(1);
}

static void ref_set(const char *cname, float v) {
  mypaint_brush_set_base_value(ref, mypaint_brush_setting_from_cname(cname), v);
}

static void ref_curve(const char *cname, const float *xy, int n) {
  MyPaintBrushSetting s = mypaint_brush_setting_from_cname(cname);
  int k;
  mypaint_brush_set_mapping_n(ref, s, MYPAINT_BRUSH_INPUT_PRESSURE, n);
  for (k = 0; k < n; k++) mypaint_brush_set_mapping_point(ref, s, MYPAINT_BRUSH_INPUT_PRESSURE, k, xy[2 * k], xy[2 * k + 1]);
}

/* draw_engine/brush.dats brush_apply_startup'in esi (apply_startup_base_values + apply_startup_dynamics). Iki tarafin
   taban degerleri kurulumdan sonra ayrica karsilastirilir (check_base_values); egriler bu listeye guvenir. */
static void ref_apply_startup(void) {
  static const float rad[] = {0.0f, -1.4f, 0.8f, 0.0f, 1.0f, 0.35f, 2.0f, 0.7f};
  static const float opm[] = {0.0f, -1.0f, 0.8f, 0.0f, 1.0f, 0.0f, 2.0f, 0.0f};
  ref_reset_settings(0);
  ref_set("opaque", 1.0f);
  ref_set("opaque_linearize", 1.0f);
  ref_set("opaque_multiply", 1.0f);
  ref_set("radius_logarithmic", 1.2f);
  ref_set("hardness", 0.1f);
  ref_set("dabs_per_actual_radius", 5.0f);
  ref_set("dabs_per_second", 40.0f);
  ref_set("slow_tracking", 3.0f);
  ref_set("tracking_noise", 0.0f);
  ref_set("anti_aliasing", 1.0f);
  ref_set("color_h", 1.0f);
  ref_set("color_s", 0.0f);
  ref_set("color_v", 0.729f);
  ref_set("paint_mode", 0.0f);
  ref_curve("radius_logarithmic", rad, 4);
  ref_curve("opaque_multiply", opm, 4);
}

static int check_base_values(int b, void *ba, const char *what) {
  int i, bad = 0;
  for (i = 0; i < N_SET; i++) {
    float o, r;
    if (set_map[i] < 0) continue;
    o = minepaint_brush_get_base_value(b, setting_at(i), ba);
    r = mypaint_brush_get_base_value(ref, (MyPaintBrushSetting)set_map[i]);
    if (memcmp(&o, &r, sizeof o) != 0) {
      fprintf(stderr, "refdiff: taban deger farkli (%s) %s ours=%a ref=%a\n", what, our_set_cname[i], o, r);
      bad = 1;
    }
  }
  return bad;
}

/* --- libm araya girmesi (ncr kipi) ---
   Yurutulebilir dosyada tanimli expf/logf/powf dinamik baglamada libmypaint'in libm cagrilarini da karsilar (ELF araya
   girme). cr_libm kapaliyken gercek glibc islevine (dlsym RTLD_NEXT) gider; acikken bizim islevlerimize (sys/fmath;
   tests/fmath/fmath_glue.dats t_*: expf/logf dogru yuvarlanmis, powf motorla ayni sadik powf_unit), yalniz onlarin
   tanim kumesinde (logf: x >= 0 ya da NaN; powf: x, y in [0, 1]); kume disinda glibc. Bizim motor libm cagirmaz (tests/engine/aa_unbounded libm'siz
   baglanir): araya girme yalniz libmypaint'i etkiler. */
float t_fm_expf(float);
float t_fm_logf(float);
float t_powf_unit(float, float);
static int cr_libm;
static float (*glibc_expf)(float), (*glibc_logf)(float), (*glibc_powf)(float, float);

float expf(float x) {
  return cr_libm ? t_fm_expf(x) : glibc_expf(x);
}

float logf(float x) {
  return cr_libm && (x >= 0.0f || isnan(x)) ? t_fm_logf(x) : glibc_logf(x);
}

float powf(float x, float y) {
  return cr_libm && x >= 0.0f && x <= 1.0f && y >= 0.0f && y <= 1.0f ? t_powf_unit(x, y) : glibc_powf(x, y);
}

/* --- Kayit --- */

static Dab ours_buf[MAX_DABS_PER_MOTION];
static Dab ref_buf[REF_CAP];
static long n_ours_s, n_ref_s, ref_overflow;
static long truncated;

static int ref_draw_dab(MyPaintSurface2 *self, float x, float y, float radius, float color_r, float color_g,
                        float color_b, float opaque, float hardness, float alpha_eraser, float aspect_ratio,
                        float angle, float lock_alpha, float colorize, float posterize, float posterize_num,
                        float paint) {
  Dab *d;
  (void)self; (void)alpha_eraser; (void)lock_alpha; (void)colorize; (void)posterize; (void)posterize_num; (void)paint;
  if (n_ref_s >= REF_CAP) {
    ref_overflow++;
    return 1;
  }
  d = &ref_buf[n_ref_s++];
  d->x = x;
  d->y = y;
  d->radius = radius;
  d->r = color_r;
  d->g = color_g;
  d->b = color_b;
  d->opaque = opaque;
  d->hardness = hardness;
  /* yuzeyin kirpmasi (mypaint-tiled-surface: aspect_ratio < 1 ise 1); bizim motor ayni kirpmayi dab'da yapar */
  d->aspect = aspect_ratio < 1.0f ? 1.0f : aspect_ratio;
  d->angle = angle;
  d->extent = NULL;
  return 1;
}

/* Bos tuval: lekeleme (smudge) fircalari seffaf siyah okur (bizim motorda lekeleme yok). */
static void ref_get_color(MyPaintSurface2 *self, float x, float y, float radius, float *r, float *g, float *b,
                          float *a, float paint) {
  (void)self; (void)x; (void)y; (void)radius; (void)paint;
  *r = *g = *b = *a = 0.0f;
}

static void ref_get_color1(MyPaintSurface *self, float x, float y, float radius, float *r, float *g, float *b,
                           float *a) {
  (void)self;
  ref_get_color(NULL, x, y, radius, r, g, b, a, 0.0f);
}

static MyPaintSurface2 surf;

/* libmypaint'in aci donusumu (helpers.c mod_arith; update_states: mod_arith(aci - viewrotation + 180, 180) - 180,
   viewrotation = 0). float islem sirasi ve double floor ayni. */
static float norm_angle(float a) {
  float t = (float)(a - 0.0f + 180.0);
  float m = (float)(t - 180.0f * floor(t / 180.0f));
  return (float)(m - 180.0);
}

static void ours_sample(int b, float x, float y, float p, double dt, float vz, void *ba) {
  n_ours_s = 0;
  if (minepaint_brush_stroke_kind(b, dt, ba) == STROKE_RESTART) {
    minepaint_brush_restart(b, x, y, p, ba);
  } else {
    Motion m = minepaint_brush_motion_begin(b, x, y, p, dt, vz, STEP_REAL, ba);
    long k = MAX_DABS_PER_MOTION;
    int cut = 0;
    while (minepaint_brush_motion_pending(m)) {
      Step s;
      Dab *d;
      if (k == 0) {
        cut = 1;
        break;
      }
      k--;
      s = minepaint_brush_motion_step(b, m, ba);
      d = &ours_buf[n_ours_s++];
      *d = s.dab;
      if (d->extent == DAB_UNBOUNDED) d->radius = (float)INFINITY;
      d->angle = norm_angle(d->angle);
      m = s.next;
    }
    minepaint_brush_motion_finish(b, m, ba);
    if (cut) {
      truncated++;
      minepaint_brush_reset(b, ba);
    }
  }
}

/* --- Karsilastirma --- */

#define NF 10
static const char *fname[NF] = {"x", "y", "radius", "r", "g", "b", "opaque", "hardness", "aspect", "angle"};

static float field(const Dab *d, int f) {
  switch (f) {
  case 0: return d->x;
  case 1: return d->y;
  case 2: return d->radius;
  case 3: return d->r;
  case 4: return d->g;
  case 5: return d->b;
  case 6: return d->opaque;
  case 7: return d->hardness;
  case 8: return d->aspect;
  default: return d->angle;
  }
}

/* Sirali tamsayi temsili: ulp mesafesi = fark (NaN ayri ele alinir). */
static int64_t ordf(float v) {
  int32_t i;
  memcpy(&i, &v, sizeof i);
  return i < 0 ? (int64_t)INT32_MIN - (int64_t)i : (int64_t)i;
}

static int same_bits(float a, float b) {
  if (isnan(a) && isnan(b)) return 1;
  return memcmp(&a, &b, sizeof a) == 0;
}

static uint64_t ulps(float a, float b) {
  int64_t d;
  if (same_bits(a, b)) return 0;
  if (isnan(a) || isnan(b)) return UINT32_MAX;
  d = ordf(a) - ordf(b);
  return (uint64_t)(d < 0 ? -d : d);
}

typedef struct {
  char name[96];
  long ours, ref, same, sample;
  int diverge;
  long first_s, first_d;
  const char *first_f;
  uint64_t maxulp[NF];
  double maxabs[NF];
} Seg;

static Seg seg;
/* Kip: 0 ref = fircalar oldugu gibi, glibc libm (gercek libmypaint); 1 neu = feat ogeleri IKI motorda notrlenmis, glibc
   libm; 2 ncr = notrlenmis ve libmypaint'in expf/logf/powf cagrilari bizim islevlerimize yonlendirilmis (asagidaki
   araya girme). neu'da olup ncr'de kaybolan fark libm kaynaklidir. */
static int mode;
static const char *const mode_name[3] = {"ref", "neu", "ncr"};
static const char *dump_seg; /* REFDIFF_DUMP=<bolum>: o bolumun ornek ve dab ciftlerini stderr'e yazar (inceleme) */
static FILE *out;
static long tot_ours, tot_ref, tot_same, tot_segs;
static char feat[1024];

static void seg_begin(const char *brush, const char *part) {
  memset(&seg, 0, sizeof seg);
  snprintf(seg.name, sizeof seg.name, "%s:%s/%s", mode_name[mode], brush, part);
  seg.first_s = -1;
}

static void sample(int b, float x, float y, float p, double dt, float vz, void *ba) {
  long i, n;
  int f;
  ours_sample(b, x, y, p, dt, vz, ba);
  n_ref_s = 0;
  mypaint_brush_stroke_to_2(ref, &surf, x, y, p, 0.0f, 0.0f, dt, vz, 0.0f, 0.0f);
  seg.ours += n_ours_s;
  seg.ref += n_ref_s;
  if (n_ours_s != n_ref_s && !seg.diverge) {
    seg.diverge = 1;
    if (seg.first_s < 0) {
      seg.first_s = seg.sample;
      seg.first_d = n_ours_s < n_ref_s ? n_ours_s : n_ref_s;
      seg.first_f = "count";
    }
  }
  n = n_ours_s < n_ref_s ? n_ours_s : n_ref_s;
  if (dump_seg && strcmp(dump_seg, seg.name) == 0) {
    fprintf(stderr, "sample %ld x=%a y=%a p=%a dt=%a vz=%a ours=%ld ref=%ld\n", seg.sample, x, y, p, dt, vz, n_ours_s,
            n_ref_s);
    for (i = 0; i < (n_ours_s > n_ref_s ? n_ours_s : n_ref_s) && i < 8; i++)
      for (f = 0; f < NF; f++)
        fprintf(stderr, "  %ld %s ours=%a ref=%a\n", i, fname[f], i < n_ours_s ? field(&ours_buf[i], f) : 0.0f,
                i < n_ref_s ? field(&ref_buf[i], f) : 0.0f);
  }
  for (i = 0; i < n; i++) {
    int eq = 1;
    for (f = 0; f < NF; f++) {
      float a = field(&ours_buf[i], f), r = field(&ref_buf[i], f);
      if (!same_bits(a, r)) {
        uint64_t u = ulps(a, r);
        double ad = fabs((double)a - (double)r);
        eq = 0;
        if (!seg.diverge) {
          if (u > seg.maxulp[f]) seg.maxulp[f] = u;
          if (ad > seg.maxabs[f] || isnan(ad)) seg.maxabs[f] = ad;
        }
        if (seg.first_s < 0) {
          seg.first_s = seg.sample;
          seg.first_d = i;
          seg.first_f = fname[f];
        }
      }
    }
    if (eq) seg.same++;
  }
  seg.sample++;
}

static void seg_end(void) {
  int f;
  uint64_t mu = 0;
  const char *st;
  for (f = 0; f < NF; f++)
    if (seg.maxulp[f] > mu) mu = seg.maxulp[f];
  st = seg.diverge ? "diverge" : (seg.first_s < 0 ? "exact" : "ulp");
  if (seg.diverge) mu = 0;
  fprintf(out, "seg %s ours=%ld ref=%ld same=%ld status=%s maxulp=%llu first=", seg.name, seg.ours, seg.ref, seg.same,
          st, (unsigned long long)mu);
  if (seg.first_s < 0) fprintf(out, "-");
  else fprintf(out, "%ld:%ld:%s", seg.first_s, seg.first_d, seg.first_f);
  fprintf(out, " u=");
  {
    int any = 0;
    for (f = 0; f < NF; f++)
      if (seg.maxulp[f]) {
        fprintf(out, "%s%s:%llu/%.3g", any ? "," : "", fname[f], (unsigned long long)seg.maxulp[f], seg.maxabs[f]);
        any = 1;
      }
    if (!any) fprintf(out, "-");
  }
  fprintf(out, " feat=%s\n", feat[0] ? feat : "-");
  tot_ours += seg.ours;
  tot_ref += seg.ref;
  tot_same += seg.same;
  tot_segs++;
}

/* Bizim motorun girdi tamponunu doldurdugu girdiler (draw_engine/brush.dats populate_input_buffer); random
   doldurulur ama uretec akisi farklidir (uygulanmamis sayilir). Egim/yon/ozel/namlu girdileri bizde hep 0'dir. */
static int inp_impl(int j) {
  return j == MYPAINT_BRUSH_INPUT_PRESSURE || j == MYPAINT_BRUSH_INPUT_SPEED1 || j == MYPAINT_BRUSH_INPUT_SPEED2 ||
         j == MYPAINT_BRUSH_INPUT_STROKE || j == MYPAINT_BRUSH_INPUT_GRIDMAP_X || j == MYPAINT_BRUSH_INPUT_GRIDMAP_Y ||
         j == MYPAINT_BRUSH_INPUT_VIEWZOOM || j == MYPAINT_BRUSH_INPUT_BRUSH_RADIUS ||
         /* T8 (2026-12-15): egimsiz kalemin notr degerleri (tilt_declination/x/y 90, ascension 0, barrel 0) ve custom
            girdisinin durumu (custom_input / custom_input_slowness) motorda uygulanir */
         j == MYPAINT_BRUSH_INPUT_TILT_DECLINATION || j == MYPAINT_BRUSH_INPUT_TILT_ASCENSION ||
         j == MYPAINT_BRUSH_INPUT_TILT_DECLINATIONX || j == MYPAINT_BRUSH_INPUT_TILT_DECLINATIONY ||
         j == MYPAINT_BRUSH_INPUT_BARREL_ROTATION || j == MYPAINT_BRUSH_INPUT_CUSTOM;
}

/* Fircada etkin olup bizim motorun uygulamadigi ayarlar (offset_by_random/radius_by_random/tracking_noise: uretec;
   bizde ya yok ya akis farkli) ve uygulanmayan girdilerin egrileri (in:<cname>). */
static void compute_features(void) {
  /* bizim motorun okudugu ayarlar (draw_engine/brush.dats) */
  static const char *impl[] = {"opaque", "opaque_multiply", "opaque_linearize", "radius_logarithmic", "hardness",
                               "anti_aliasing", "dabs_per_basic_radius", "dabs_per_actual_radius", "dabs_per_second",
                               "gridmap_scale", "gridmap_scale_x", "gridmap_scale_y", "speed1_slowness",
                               "speed2_slowness", "speed1_gamma", "speed2_gamma", "slow_tracking",
                               "slow_tracking_per_dab", "color_h", "color_s", "color_v", "stroke_duration_logarithmic",
                               "stroke_holdtime", "elliptical_dab_ratio", "elliptical_dab_angle", "pressure_gain_log",
                               "custom_input", "custom_input_slowness",
                               "tracking_noise", "paint_mode"};
  int i, j, k;
  int used_in[MYPAINT_BRUSH_INPUTS_COUNT] = {0};
  feat[0] = 0;
  for (i = 0; i < N_SET; i++) {
    int s = set_map[i], is_impl = 0, active;
    if (s < 0) continue;
    for (j = 0; j < MYPAINT_BRUSH_INPUTS_COUNT; j++)
      if (mypaint_brush_get_mapping_n(ref, (MyPaintBrushSetting)s, (MyPaintBrushInput)j) > 0) used_in[j] = 1;
    for (k = 0; k < (int)(sizeof impl / sizeof impl[0]); k++)
      if (strcmp(impl[k], our_set_cname[i]) == 0) is_impl = 1;
    active = !mypaint_brush_is_constant(ref, (MyPaintBrushSetting)s) ||
             mypaint_brush_get_base_value(ref, (MyPaintBrushSetting)s) != minepaint_brush_setting_def(i);
    /* tracking_noise: bizim motorda yok; yalniz > 0 iken etkin */
    if (strcmp(our_set_cname[i], "tracking_noise") == 0)
      active = mypaint_brush_get_base_value(ref, (MyPaintBrushSetting)s) != 0.0f, is_impl = 0;
    /* elips orani > 1: libmypaint dab sayimini elips uzakligiyla yapar */
    if (strcmp(our_set_cname[i], "elliptical_dab_ratio") == 0)
      active = !mypaint_brush_is_constant(ref, (MyPaintBrushSetting)s) ||
               mypaint_brush_get_base_value(ref, (MyPaintBrushSetting)s) > 1.0f,
      is_impl = 0;
    if (!is_impl && active) {
      strncat(feat, feat[0] ? "," : "", sizeof feat - strlen(feat) - 1);
      strncat(feat, our_set_cname[i], sizeof feat - strlen(feat) - 1);
    }
  }
  if (unsupported_used) strncat(feat, feat[0] ? ",softness(1.6.1'de yok)" : "softness(1.6.1'de yok)",
                                sizeof feat - strlen(feat) - 1);
  for (j = 0; j < MYPAINT_BRUSH_INPUTS_COUNT; j++)
    if (used_in[j] && !inp_impl(j)) {
      strncat(feat, feat[0] ? ",in:" : "in:", sizeof feat - strlen(feat) - 1);
      strncat(feat, mypaint_brush_input_info((MyPaintBrushInput)j)->cname, sizeof feat - strlen(feat) - 1);
    }
}

void *input_at(int k);

/* REFDIFF_DUMP fircasinin varsayilan disi ayarlari ve egrileri (libmypaint tarafindan okunur; inceleme) */
static void dump_settings(void) {
  int i, j, k;
  for (i = 0; i < N_SET; i++) {
    MyPaintBrushSetting s = (MyPaintBrushSetting)set_map[i];
    float bv;
    if (set_map[i] < 0) continue;
    bv = mypaint_brush_get_base_value(ref, s);
    if (bv == minepaint_brush_setting_def(i) && mypaint_brush_is_constant(ref, s)) continue;
    fprintf(stderr, "set %s base=%g", our_set_cname[i], bv);
    for (j = 0; j < MYPAINT_BRUSH_INPUTS_COUNT; j++) {
      int n = mypaint_brush_get_mapping_n(ref, s, (MyPaintBrushInput)j);
      if (n == 0) continue;
      fprintf(stderr, " %s[", mypaint_brush_input_info((MyPaintBrushInput)j)->cname);
      for (k = 0; k < n; k++) {
        float x, y;
        mypaint_brush_get_mapping_point(ref, s, (MyPaintBrushInput)j, k, &x, &y);
        fprintf(stderr, "%s(%g,%g)", k ? " " : "", x, y);
      }
      fprintf(stderr, "]");
    }
    fprintf(stderr, "\n");
  }
}

static void clear_input(int b, int i, int k, void *ba) {
  if (mypaint_brush_get_mapping_n(ref, (MyPaintBrushSetting)set_map[i], (MyPaintBrushInput)inp_map[k]) > 0)
    __wrap_draw_engine_brush_set_mapping_n(b, setting_at(i), input_at(k), 0, ba);
}

/* Yuklenen fircada ogeleri IKI motorda da notrler (neu/ncr kiplerinde fircanin feat listesi; inceleme icin
   REFDIFF_EXTRA=<ogeler> eklenir, kapi kullanmaz). Oge: ayar cname'i (taban = bizim varsayilan, egriler silinir),
   `cname=deger` (taban = deger, egriler silinir) ya da `in:<girdi>` (her ayarda o girdinin egrisi silinir). Oge disi
   sozcukler (softness notu) yok sayilir. */
static void neutralize(int b, const char *spec, void *ba) {
  char buf[2048], *tok, *save = NULL;
  int i, k;
  snprintf(buf, sizeof buf, "%s", spec);
  for (tok = strtok_r(buf, ",", &save); tok; tok = strtok_r(NULL, ",", &save)) {
    if (strncmp(tok, "in:", 3) == 0) {
      int j = (int)mypaint_brush_input_from_cname(tok + 3);
      for (k = 0; k < N_INP; k++)
        if (inp_map[k] == j)
          for (i = 0; i < N_SET; i++)
            if (set_map[i] >= 0) clear_input(b, i, k, ba);
      continue;
    }
    {
      char *eq = strchr(tok, '=');
      float v = 0.0f;
      if (eq) {
        *eq = 0;
        v = strtof(eq + 1, NULL);
      }
      for (i = 0; i < N_SET; i++)
        if (strcmp(our_set_cname[i], tok) == 0 && set_map[i] >= 0) {
          __wrap_draw_engine_brush_set_base_value(b, setting_at(i), eq ? v : minepaint_brush_setting_def(i), ba);
          for (k = 0; k < N_INP; k++) clear_input(b, i, k, ba);
        }
    }
  }
}

/* --- Senaryo (tests/engine/engine_trace.c ornekleri; her bolum bir capayla baslar) --- */

/* Bolum capasi: (x, y, p) noktasinda iki yeniden baslatma (dtime > 5) ve bir "oturtma" ornegi (ayni nokta, dtime =
   1e-30). Ikinci yeniden baslatma libmypaint'in yumusatilmis yeniden baslatma konumunu girdinin kendisine oturtur.
   Oturtma ornegi dab oranlarini iki tarafta durumlara yazar: libmypaint brush_reset DABS_PER_* durumlarini sifirlar ve
   state_based_dab_count ilk harekette dabs_per_second icin 0 kullanir (yalniz NaN tabana duser); bizim restart_stroke
   durumlari taban degerlerden kurar (seed_dab_rates). Oturtma ornegi uzaklik 0 ve dt ~ 0 oldugundan iki tarafta da
   dab cizmez; bizde kalan kismi dab 40 * 1e-30 mertebesindedir (sonraki adimda 1 - kismi = 1). Iki farkin kendisi capasiz
   startup/s200raw bolumunde belgelidir. */
static void anchor(int b, float x, float y, float p, float vz, void *ba) {
  sample(b, x, y, p, 6.0, vz, ba);
  sample(b, x, y, p, 6.0, vz, ba);
  sample(b, x, y, p, 1e-30, vz, ba);
}

static void stroke(int b, int steps, float x0, float y0, int anchored, void *ba) {
  int i;
  for (i = 0; i < steps; i++) {
    float x = x0 + 3.1f * (float)i;
    float y = y0 + 40.0f * sinf((float)i * 0.11f);
    float p = 0.2f + 0.6f * (float)((i * 37) % 100) / 100.0f;
    double dt = 0.016 + 0.001 * (double)(i % 5);
    if (i == 0 && anchored) anchor(b, x, y, p, 1.0f, ba);
    else sample(b, x, y, p, dt, 1.0f, ba);
  }
}

static void edge(int b, const char *brush, void *ba) {
  float nan = nanf(""), inf = (float)INFINITY;
  int i;
  seg_begin(brush, "e0");
  anchor(b, 10.0f, 10.0f, 0.5f, 1.0f, ba);
  sample(b, 400.0f, 300.0f, 0.9f, 0.004, 1.0f, ba);
  sample(b, -300.0f, 800.0f, 1.0f, 0.001, 2.5f, ba);
  sample(b, -2990.0f + 2690.0f, 4010.0f - 3200.0f, 0.0f, 0.0, 1.0f, ba);
  sample(b, -2980.0f + 2690.0f, 4020.0f - 3200.0f, 0.3f, -0.5, 1.0f, ba);
  sample(b, -2970.0f + 2690.0f, 4030.0f - 3200.0f, -0.7f, 0.016, 0.01f, ba);
  sample(b, -2960.0f + 2690.0f, 4040.0f - 3200.0f, 0.4f, 0.016, 50.0f, ba);
  for (i = 0; i < 12; i++) sample(b, -270.0f + 1.0f * (float)i, 840.0f, 0.6f, 0.0005, 1.0f, ba);
  seg_end();
  seg_begin(brush, "e1");
  anchor(b, 1e6f, 1e6f, 0.5f, 1.0f, ba);
  sample(b, 1e6f + 0.5f, 1e6f, 0.5f, 0.016, 1.0f, ba);
  seg_end();
  /* engine_trace'te NaN ornekleri 1e6'dan sonra gelir; libmypaint NaN/sonsuz koordinati (0, 0, basinc 0, zoom 0)
     yapar ve 1e6'dan 0'a milyonlarca dab cizerdi (yavas). NaN ornekleri burada yakin bir capadan sonra verilir. */
  seg_begin(brush, "e1n");
  anchor(b, 50.0f, 50.0f, 0.5f, 1.0f, ba);
  sample(b, nan, 50.0f, 0.5f, 0.016, 1.0f, ba);
  sample(b, 60.0f, nan, 0.5f, 0.016, 1.0f, ba);
  sample(b, 70.0f, 70.0f, nan, 0.016, 1.0f, ba);
  seg_end();
  seg_begin(brush, "e2");
  anchor(b, 80.0f, 80.0f, 0.5f, 1.0f, ba);
  sample(b, 90.0f, 85.0f, 0.5f, 0.016, 1.0f, ba);
  seg_end();
  /* sonsuz koordinat ayri bolumde (yalniz capa + gecersiz girdi): e1n ile ayni sapma sinifi */
  seg_begin(brush, "e2i");
  anchor(b, 90.0f, 85.0f, 0.5f, 1.0f, ba);
  sample(b, inf, 85.0f, 0.5f, 0.016, 1.0f, ba);
  seg_end();
  seg_begin(brush, "e3");
  anchor(b, 95.0f, 90.0f, 0.5f, 1.0f, ba);
  sample(b, 100.0f, 95.0f, 0.5f, 0.016, nan, ba);
  seg_end();
  seg_begin(brush, "e4");
  anchor(b, 105.0f, 95.0f, 0.5f, 1.0f, ba);
  for (i = 0; i < 20; i++) sample(b, 105.0f + 150.0f * (float)i, 95.0f - 90.0f * (float)i, 0.8f, 0.002, 1.0f, ba);
  seg_end();
}

static void reset_both(int b, void *ba) {
  minepaint_brush_reset(b, ba);
  mypaint_brush_reset(ref);
}

/* Taze firca: arena + MyPaintBrush; baslangic fircasi, istenirse katalog fircasi. */
static int run_brush(int g, int i) {
  void *ba = brush_arena_new();
  int b, bad;
  char label[80];
  ref = mypaint_brush_new();
  unsupported_used = 0;
  b = minepaint_brush_new(ba);
  minepaint_brush_apply_startup(b, ba);
  ref_apply_startup();
  if (g >= 0) {
    catalog_apply_brush(b, (void *)(intptr_t)g, i, ba);
    snprintf(label, sizeof label, "%d.%d.%s", g, i, brush_name((void *)(intptr_t)g, i));
  } else {
    snprintf(label, sizeof label, "startup");
  }
  bad = check_base_values(b, ba, label);
  compute_features();
  if (mode > 0) {
    char spec[1200];
    const char *extra = getenv("REFDIFF_EXTRA");
    snprintf(spec, sizeof spec, "%s%s%s", feat, extra ? "," : "", extra ? extra : "");
    neutralize(b, spec, ba);
    bad |= check_base_values(b, ba, label);
    compute_features();
  }
  if (dump_seg) {
    char pre[120];
    snprintf(pre, sizeof pre, "%s:%s/", mode_name[mode], label);
    if (strncmp(dump_seg, pre, strlen(pre)) == 0) dump_settings();
  }
  if (g < 0) {
    /* capasiz: engine_trace'in ilk vurusu (libmypaint yeniden baslatmadan once yumusatir) */
    seg_begin(label, "s200raw");
    stroke(b, 200, 100.0f, 200.0f, 0, ba);
    seg_end();
    reset_both(b, ba);
    seg_begin(label, "s60");
    stroke(b, 60, 300.0f, 100.0f, 1, ba);
    seg_end();
  } else {
    reset_both(b, ba);
    seg_begin(label, "s70");
    stroke(b, 70, 50.0f + 10.0f * (float)i, 150.0f + 20.0f * (float)g, 1, ba);
    seg_end();
  }
  reset_both(b, ba);
  edge(b, label, ba);
  mypaint_brush_unref(ref);
  ref = NULL;
  brush_arena_free(ba);
  return bad;
}

static int init_maps(void) {
  int i, k, bad = 0;
  if (N_SET != 65 || N_INP != MYPAINT_BRUSH_INPUTS_COUNT) {
    fprintf(stderr, "refdiff: kimlik sayilari beklenmedik: ayar %d girdi %d\n", N_SET, N_INP);
    return 1;
  }
  for (i = 0; i < N_SET; i++) {
    MyPaintBrushSetting s = mypaint_brush_setting_from_cname(our_set_cname[i]);
    set_map[i] = (int)s;
    if ((int)s >= 0) {
      float d = mypaint_brush_setting_info(s)->def, o = minepaint_brush_setting_def(i);
      if (d != o) fprintf(out, "defaults %s ours=%a ref=%a\n", our_set_cname[i], o, d);
    } else {
      fprintf(out, "missing %s\n", our_set_cname[i]);
    }
  }
  for (i = 0; i < N_INP; i++) {
    inp_map[i] = -1;
    for (k = 0; k < (int)(sizeof inp_pairs / sizeof inp_pairs[0]); k++)
      if (strcmp(inp_pairs[k][0], our_inp_ctor[i]) == 0)
        inp_map[i] = (int)mypaint_brush_input_from_cname(inp_pairs[k][1]);
    if (inp_map[i] < 0) {
      fprintf(stderr, "refdiff: girdi eslenemedi: %s\n", our_inp_ctor[i]);
      bad = 1;
    }
  }
  return bad;
}

int main(int argc, char **argv) {
  int g, i, bad = 0;
#define DL(n) n();
#include "engine_dl.h"
#undef DL
  dump_seg = getenv("REFDIFF_DUMP");
  if (argc != 2 || !(out = fopen(argv[1], "w"))) {
    fprintf(stderr, "kullanim: refdiff <rapor>\n");
    return 2;
  }
  memset(&surf, 0, sizeof surf);
  surf.parent.get_color = ref_get_color1;
  surf.draw_dab_pigment = ref_draw_dab;
  surf.get_color_pigment = ref_get_color;
  glibc_expf = (float (*)(float))dlsym(RTLD_NEXT, "expf");
  glibc_logf = (float (*)(float))dlsym(RTLD_NEXT, "logf");
  glibc_powf = (float (*)(float, float))dlsym(RTLD_NEXT, "powf");
  if (!glibc_expf || !glibc_logf || !glibc_powf) {
    fprintf(stderr, "refdiff: glibc expf/logf/powf bulunamadi\n");
    return 2;
  }
  if (init_maps()) return 2;
  for (mode = 0; mode < 3; mode++) {
    cr_libm = mode == 2;
    bad |= run_brush(-1, 0);
    for (g = 0; g < 8; g++) {
      if (g == 3) continue; /* favoriler: bos set */
      for (i = 0; i < 4; i++) bad |= run_brush(g, i);
    }
  }
  cr_libm = 0;
  fprintf(out, "total ours=%ld ref=%ld same=%ld segs=%ld truncated=%ld ref_overflow=%ld\n", tot_ours, tot_ref, tot_same,
          tot_segs, truncated, ref_overflow);
  fclose(out);
  return bad ? 3 : 0;
}
