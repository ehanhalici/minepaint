/* tests/proofs/session.c: ui/session.dats satir ayristiricilari (P3), patsopt'un URETTIGI C uzerinde.
   Guvenilen taban: libc sscanf (sys/libc.sats `mac#sscanf`). Burada SOZLESMESIYLE modellenir: donus -1 (EOF) ya da
   0..k (k = bicimdeki donusum sayisi); yalniz ilk n donusumun cikti gostericisine KEYFI deger (her int, her float bit
   deseni, NaN/inf dahil) yazilir. Ayristirici kodu (scan_* / slider_of / parse_from / session_load_line ve cagirdigi
   state.dats, palette.dats, sidebar_state.dats, slider_id.dats, brushes/catalog.dats, effect/need.dats) uretilen C'dir.
   Her cagri bir IZ girdisi birakir (donus, bicim dizgesi, yazilan degerler); beklenen sonuc (kehanet `spec`) bu izden ve
   ayristirici girdisi OLMAYAN ilk durumdan hesaplanir (satir bicimi -> tipli aralik; dosya sirasi: swatch, active_swatch,
   group, brush, scroll, color, dock, bg, 8 kaydirici). bg satirinin RGB'si draw_engine/color.dats hsv_to_rgb'nin
   (ayri birim, k.hsv_to_rgb*) ciktisidir: ozellik "RGB HSV'den turetilir" (session.dats bg_of). Cagri yeri ayni gercek
   islevi cagiran bir kayit sarmalayicisina yonlendirilir (#define; govde uretilen C'dir, model degil): kehanet donusun
   kendisini kullanir, ayni float devresi iki kez cozulmez (bellek). Ilk durum: UiState degismezini saglayan keyfi deger (MP_ASSUME_TYPE). */
#include "proof.h"
#include <stdarg.h>
#define hsv_to_rgb mp_session_hsv_to_rgb
#include "ui_session_dats.c"
#undef hsv_to_rgb
typedef __typeof__(mp_session_hsv_to_rgb(0.0f, 0.0f, 0.0f)) RGB3;
extern RGB3 hsv_to_rgb(float h, float s, float v); /* draw_engine/color.dats (ayri birim) */
static int hc_n, hc_want;
static float hc_in[3];
static RGB3 hc_out;
RGB3 mp_session_hsv_to_rgb(float h, float s, float v) {
  RGB3 r = hsv_to_rgb(h, s, v);
  hc_n++;
  hc_in[0] = h; hc_in[1] = s; hc_in[2] = v;
  hc_out = r;
  return r;
}

typedef R_ui_session__edge_hover_time__dock_ready UI; /* UiState (uretilen yerlesim; ad tests/proofs/gen_names.py) */
typedef R_ui_session__matched__why LR; /* LineResult */

/* ---- sscanf modeli + iz ---- */
typedef struct {
  int n;
  const char *fmt;
  int iv;
  float fv[3];
} call_t;
static call_t tr[24];
static int ntr;
/* Bolme (yalniz session_load_line kosumlarinda): ff_on iken ilk eslesen anahtarin sirasi ff'dir (ff = NKEY: hicbiri); c. cagri
   (c < ff) eslesmez (n < k), c = ff eslesir (n = k). Girdi uzayini kesin ayirir (ff'nin araligi ispat girisinde). */
static int ff_on, ff;
static void *rb[4096]; /* ret tamponu: baslangicta 0 (static); yazimlar disinda kalan yerler 0 kalmali */

int sscanf(const char *restrict s, const char *restrict fmt, ...) {
  __CPROVER_assert(__CPROVER_r_ok(s, 256), "sscanf: satir tamponu 256 bayt okunur");
  int k = 0;
  char kind[4];
  for (int i = 0; fmt[i]; i++)
    if (fmt[i] == '%') {
      MP_ASSUME_EXTERNAL(k < 4);
      kind[k++] = fmt[i + 1];
    }
  int n = nondet_int();
  MP_ASSUME_EXTERNAL(n >= -1 && n <= k);
  if (ff_on) {
    if (ntr < ff) MP_ASSUME_EXTERNAL(n < k);
    else MP_ASSUME_EXTERNAL(n == k);
  }
  __CPROVER_assert(ntr < 24, "iz tavani");
  call_t *c = &tr[ntr++];
  c->n = n;
  c->fmt = fmt;
  c->iv = 0;
  c->fv[0] = c->fv[1] = c->fv[2] = 0.0f;
  va_list ap;
  va_start(ap, fmt);
  int fi = 0;
  for (int j = 0; j < k; j++) {
    if (kind[j] == 'd') {
      int *p = va_arg(ap, int *);
      if (j < n) { *p = nondet_int(); c->iv = *p; }
    } else {
      float *p = va_arg(ap, float *);
      if (j < n) { *p = nondet_float(); c->fv[fi] = *p; }
      fi++;
    }
  }
  va_end(ap);
  return n;
}

/* ---- durum ---- */
static int feq(float a, float b) { return f_bits(a) == f_bits(b) || a == b; }
static int same_ui(const UI *a, const UI *b) {
  return d_bits(a->atslab__edge_hover_time) == d_bits(b->atslab__edge_hover_time) && feq(a->atslab__cur_r, b->atslab__cur_r) &&
         feq(a->atslab__cur_g, b->atslab__cur_g) && feq(a->atslab__cur_b, b->atslab__cur_b) &&
         feq(a->atslab__cur_h, b->atslab__cur_h) && feq(a->atslab__cur_s, b->atslab__cur_s) &&
         feq(a->atslab__cur_v, b->atslab__cur_v) && feq(a->atslab__val0, b->atslab__val0) &&
         feq(a->atslab__val1, b->atslab__val1) && feq(a->atslab__val2, b->atslab__val2) &&
         feq(a->atslab__val3, b->atslab__val3) && feq(a->atslab__val4, b->atslab__val4) &&
         feq(a->atslab__val5, b->atslab__val5) && feq(a->atslab__val6, b->atslab__val6) &&
         feq(a->atslab__val7, b->atslab__val7) && a->atslab__active_drag.atslab__kind == b->atslab__active_drag.atslab__kind &&
         a->atslab__active_drag.atslab__slider == b->atslab__active_drag.atslab__slider &&
         a->atslab__active_group == b->atslab__active_group && a->atslab__sidebar == b->atslab__sidebar &&
         a->atslab__dock == b->atslab__dock && a->atslab__settings == b->atslab__settings &&
         feq(a->atslab__bg_r, b->atslab__bg_r) && feq(a->atslab__bg_g, b->atslab__bg_g) &&
         feq(a->atslab__bg_b, b->atslab__bg_b) && feq(a->atslab__bg_h, b->atslab__bg_h) &&
         feq(a->atslab__bg_s, b->atslab__bg_s) && feq(a->atslab__bg_v, b->atslab__bg_v) &&
         a->atslab__set_page == b->atslab__set_page &&
         a->atslab__hex_edit == b->atslab__hex_edit && a->atslab__hex_dock == b->atslab__hex_dock &&
         a->atslab__hex_len == b->atslab__hex_len && a->atslab__hex_val == b->atslab__hex_val &&
         a->atslab__brush_sel.atslab__grp == b->atslab__brush_sel.atslab__grp &&
         a->atslab__brush_sel.atslab__found == b->atslab__brush_sel.atslab__found &&
         a->atslab__brush_sel.atslab__at == b->atslab__brush_sel.atslab__at &&
         a->atslab__saved_brush.atslab__found == b->atslab__saved_brush.atslab__found &&
         a->atslab__saved_brush.atslab__at == b->atslab__saved_brush.atslab__at &&
         a->atslab__sl_load == b->atslab__sl_load &&
         a->atslab__brush_scroll == b->atslab__brush_scroll && a->atslab__panel_h == b->atslab__panel_h &&
         a->atslab__active_swatch.atslab__found == b->atslab__active_swatch.atslab__found &&
         a->atslab__active_swatch.atslab__at == b->atslab__active_swatch.atslab__at && a->atslab__pal == b->atslab__pal &&
         a->atslab__txt == b->atslab__txt && a->atslab__vtxt == b->atslab__vtxt &&
         a->atslab__rejects.atslab__panel_size == b->atslab__rejects.atslab__panel_size &&
         a->atslab__rejects.atslab__wheel_input == b->atslab__rejects.atslab__wheel_input &&
         a->atslab__rejects.atslab__text_clip == b->atslab__rejects.atslab__text_clip &&
         a->atslab__scale == b->atslab__scale && a->atslab__dock_pal == b->atslab__dock_pal &&
         a->atslab__dock_ready == b->atslab__dock_ready;
}
static int same_pal(const float *a, const float *b) {
  for (int i = 0; i < 36; i++)
    if (!feq(a[i], b[i])) return 0;
  return 1;
}
/* Oturumdan okunan kaydirici k (ui.sats SliderLoads: bit k). */
static void slp_set(UI *u, int k) { u->atslab__sl_load = (unsigned char)(u->atslab__sl_load | (1u << k)); }
static float *valp(UI *u, int k) {
  switch (k) {
  case 0: return &u->atslab__val0;
  case 1: return &u->atslab__val1;
  case 2: return &u->atslab__val2;
  case 3: return &u->atslab__val3;
  case 4: return &u->atslab__val4;
  case 5: return &u->atslab__val5;
  case 6: return &u->atslab__val6;
  default: return &u->atslab__val7;
  }
}

/* UiState degismezi (ui.sats): Selection, SwatchSel, ScrollPos, ScreenExtent, SetPage, HexLen, HexVal araliklari;
   kurucu etiketleri (DragKind 7, BrushGroup 8, SidebarMode/DockSide/SettingsMode 2). */
static void mk_state(UI *u, float *pal, char *txt, char *vtxt) {
  u->atslab__edge_hover_time = nondet_double();
  u->atslab__cur_r = nondet_float(); u->atslab__cur_g = nondet_float(); u->atslab__cur_b = nondet_float();
  u->atslab__cur_h = nondet_float(); u->atslab__cur_s = nondet_float(); u->atslab__cur_v = nondet_float();
  u->atslab__val0 = nondet_float(); u->atslab__val1 = nondet_float(); u->atslab__val2 = nondet_float();
  u->atslab__val3 = nondet_float(); u->atslab__val4 = nondet_float(); u->atslab__val5 = nondet_float();
  u->atslab__val6 = nondet_float(); u->atslab__val7 = nondet_float();
  int dk = nondet_int(), ds = nondet_int(), g = nondet_int(), sb = nondet_int();
  int dock = nondet_int(), st = nondet_int();
  MP_ASSUME_TYPE(dk >= 0 && dk < 7 && ds >= 0 && ds < 8 && g >= 0 && g < 8 && sb >= 0 && sb < 2 && dock >= 0 &&
                 dock < 2 && st >= 0 && st < 2);
  u->atslab__dock = TAG(dock);
  u->atslab__settings = TAG(st);
  u->atslab__bg_r = nondet_float(); u->atslab__bg_g = nondet_float(); u->atslab__bg_b = nondet_float();
  u->atslab__bg_h = nondet_float(); u->atslab__bg_s = nondet_float(); u->atslab__bg_v = nondet_float();
  u->atslab__set_page = nondet_int();
  MP_ASSUME_TYPE(u->atslab__set_page >= 0 && u->atslab__set_page <= 1);
  u->atslab__hex_edit = nondet_bool();
  u->atslab__hex_dock = nondet_bool();
  u->atslab__hex_len = nondet_int();
  MP_ASSUME_TYPE(u->atslab__hex_len >= 0 && u->atslab__hex_len <= 6);
  u->atslab__hex_val = nondet_int();
  MP_ASSUME_TYPE(u->atslab__hex_val >= 0 && u->atslab__hex_val <= 16777215);
  u->atslab__active_drag.atslab__kind = TAG(dk);
  u->atslab__active_drag.atslab__slider = TAG(ds);
  u->atslab__active_group = TAG(g);
  u->atslab__sidebar = TAG(sb);
  {
    /* BrushSel: grup etiketi [0, 8), indeks grubun sayisinin altinda (bulunduysa) ya da 0 (brushes/brush_group.sats) */
    static const int cnt[8] = {19, 35, 36, 0, 28, 23, 35, 20};
    int bg = nondet_int(), bat = nondet_int();
    _Bool bf = nondet_bool();
    MP_ASSUME_TYPE(bg >= 0 && bg < 8 && bat >= 0 && (bat < cnt[bg] || (!bf && bat == 0)));
    u->atslab__brush_sel.atslab__grp = TAG(bg);
    u->atslab__brush_sel.atslab__found = bf;
    u->atslab__brush_sel.atslab__at = bat;
  }
  u->atslab__saved_brush.atslab__found = nondet_bool();
  u->atslab__saved_brush.atslab__at = nondet_int();
  MP_ASSUME_TYPE(u->atslab__saved_brush.atslab__at >= 0 &&
                 (u->atslab__saved_brush.atslab__found || u->atslab__saved_brush.atslab__at == 0));
  u->atslab__sl_load = nondet_uchar();
  u->atslab__brush_scroll = nondet_int();
  MP_ASSUME_TYPE(u->atslab__brush_scroll >= 0 && u->atslab__brush_scroll <= 65535);
  u->atslab__panel_h = nondet_int();
  MP_ASSUME_TYPE(u->atslab__panel_h >= 0 && u->atslab__panel_h <= 65535);
  u->atslab__active_swatch.atslab__found = nondet_bool();
  u->atslab__active_swatch.atslab__at = nondet_int();
  MP_ASSUME_TYPE(u->atslab__active_swatch.atslab__at >= 0 && u->atslab__active_swatch.atslab__at < 12 &&
                 (u->atslab__active_swatch.atslab__found || u->atslab__active_swatch.atslab__at == 0));
  for (int i = 0; i < 36; i++) pal[i] = nondet_float();
  u->atslab__pal = pal;
  u->atslab__txt = txt;
  u->atslab__vtxt = vtxt;
  u->atslab__rejects.atslab__panel_size = nondet_bool();
  u->atslab__rejects.atslab__wheel_input = nondet_bool();
  u->atslab__rejects.atslab__text_clip = nondet_bool();
}

/* ---- kehanet: satir anahtarlari, dosya sirasiyla (0..7 tekil, 8..15 kaydirici 0..7) ---- */
#define NKEY 16
#define KSL 8 /* ilk kaydirici anahtari = LineKey KeySliders etiketi */
static const char *const FMT[NKEY] = {"swatch %d %f %f %f", "active_swatch %d", "group %d", "brush %d", "scroll %d",
                                      "color %f %f %f", "dock %d", "bg %f %f %f", "size %f", "opaque %f",
                                      "sharp %f", "grain %f", "pigment %f", "smooth %f", "pressure %f", "twist %f"};
static const int NEED[NKEY] = {4, 1, 1, 1, 1, 3, 1, 3, 1, 1, 1, 1, 1, 1, 1, 1};
static float flit(int tag) { return (float)FLIT_NUM[tag] / (float)FLIT_DEN[tag]; }
static float slo(int k) {
  static const int t[8] = {TAG_FL_m2, TAG_FL_0, TAG_FL_0, TAG_FL_0, TAG_FL_0, TAG_FL_0, TAG_FL_m1_8, TAG_FL_1};
  return flit(t[k]);
}
static float shi(int k) {
  static const int t[8] = {TAG_FL_6, TAG_FL_2, TAG_FL_1, TAG_FL_25, TAG_FL_1, TAG_FL_10, TAG_FL_1_8, TAG_FL_10};
  return flit(t[k]);
}
static int streq(const char *a, const char *b) {
  for (int i = 0; i < 32; i++) {
    if (a[i] != b[i]) return 0;
    if (!a[i]) return 1;
  }
  return 0;
}
static int unit(float v) { return v >= 0.0f && v <= 1.0f; }

/* Ret kodlari = SessionReject etiketi (need.sats sirasi): 1 SwatchIndex, 2 SwatchColor, 3 ActiveSwatch, 4 Group,
   5 BrushNegative, 6 Scroll, 7 Color, 8 Slider, 9 Dock, 10 Background, 11 UnknownLine. 0 = kabul. */
#define R_UNKNOWN 11
static int apply_key(int key, const call_t *c, UI *e, float *pe) {
  int code = c->iv;
  switch (key) {
  case 0:
    if (!(code >= 0 && code < 12)) return 1;
    if (!(unit(c->fv[0]) && unit(c->fv[1]) && unit(c->fv[2]))) return 2;
    pe[3 * code] = c->fv[0]; pe[3 * code + 1] = c->fv[1]; pe[3 * code + 2] = c->fv[2];
    return 0;
  case 1:
    if (code == -1) { e->atslab__active_swatch.atslab__found = 0; e->atslab__active_swatch.atslab__at = 0; return 0; }
    if (code >= 0 && code < 12) { e->atslab__active_swatch.atslab__found = 1; e->atslab__active_swatch.atslab__at = code; return 0; }
    return 3;
  case 2:
    if (code >= 0 && code < 8) { e->atslab__active_group = TAG(code); return 0; }
    return 4;
  case 3:
    if (code == -1) { e->atslab__saved_brush.atslab__found = 0; e->atslab__saved_brush.atslab__at = 0; return 0; }
    if (code >= 0 && code < INT_MAX) { e->atslab__saved_brush.atslab__found = 1; e->atslab__saved_brush.atslab__at = code; return 0; }
    return 5;
  case 4:
    if (code >= 0 && code <= 65535) { e->atslab__brush_scroll = code / 4; return 0; } /* dosyada firca, durumda satir (F7) */
    return 6;
  case 5:
    if (unit(c->fv[0]) && unit(c->fv[1]) && unit(c->fv[2])) {
      e->atslab__cur_r = c->fv[0]; e->atslab__cur_g = c->fv[1]; e->atslab__cur_b = c->fv[2];
      return 0;
    }
    return 7;
  case 6: /* dock: 0 sag (DockRight), 1 sol (DockLeft) */
    if (code == 0 || code == 1) { e->atslab__dock = TAG(code); return 0; }
    return 9;
  case 7: /* bg: h,s,v in [0,1] -> bg_hsv = (h,s,v), bg_rgb = hsv_to_rgb(h,s,v) */
    if (unit(c->fv[0]) && unit(c->fv[1]) && unit(c->fv[2])) {
      hc_want = 1;
      MP_CHECK(f_bits(hc_in[0]) == f_bits(c->fv[0]) && f_bits(hc_in[1]) == f_bits(c->fv[1]) &&
                   f_bits(hc_in[2]) == f_bits(c->fv[2]),
               "bg: hsv_to_rgb okunan (h, s, v) ile cagrilir");
      RGB3 rgb = hc_out;
      e->atslab__bg_h = c->fv[0]; e->atslab__bg_s = c->fv[1]; e->atslab__bg_v = c->fv[2];
      e->atslab__bg_r = rgb.atslab__0; e->atslab__bg_g = rgb.atslab__1; e->atslab__bg_b = rgb.atslab__2;
      return 0;
    }
    return 10;
  default: {
    int k = key - KSL;
    float v = c->fv[0];
    if (v >= slo(k) && v <= shi(k)) { *valp(e, k) = v; slp_set(e, k); return 0; } /* F4: okundu isareti */
    return 8;
  }
  }
}

typedef struct { int matched; int code; } spec_t;
/* Anahtarlar k0..k1 sirayla denenir (iz girdisi t = anahtar - k0). Iz seklini (cagri sayisi, bicimler: dogru anahtar
   dogru bicimle, ilk eslesmede durma) iddia eder; beklenen ilk durumu (e, pe) hesaplar. */
static spec_t spec(int k0, int k1, UI *e, float *pe) {
  spec_t s = {0, 0};
  int t = 0;
  int found = -1;
  for (; t <= k1 - k0 && found < 0; t++) {
    MP_CHECK(t < ntr, "iz: sonraki anahtar denenmeli");
    MP_CHECK(streq(tr[t].fmt, FMT[k0 + t]), "iz: anahtar dogru bicimle denendi");
    if (tr[t].n == NEED[k0 + t]) { found = t; s.matched = 1; s.code = apply_key(k0 + t, &tr[t], e, pe); }
  }
  MP_CHECK(ntr == t, "iz: ilk eslesmede durur, eslesme yoksa tum anahtarlar denenir");
  return s;
}
static void check_lr(spec_t s, LR r, UI *u, float *pal, UI *e, float *pe) {
  MP_CHECK((r.atslab__matched ? 1 : 0) == s.matched, "matched <-> anahtar bicimi eslesti");
  MP_CHECK((r.atslab__rejected ? 1 : 0) == (s.code != 0), "rejected <-> deger tipli araligin disinda");
  MP_CHECK(s.code == 0 || r.atslab__why == TAG(s.code), "ret nedeni = ilgili SessionReject");
  MP_CHECK(hc_n == hc_want, "hsv_to_rgb yalniz kabul edilen bg satirinda ve bir kez cagrilir");
  MP_CHECK(same_ui(u, e), "UiState: yalniz beklenen alan degisir (ret/eslesmemede hicbiri)");
  MP_CHECK(same_pal(pal, pe), "palet: yalniz beklenen girdiler degisir");
}

#define SETUP \
  UI u, e; float pal[36], pe[36]; char txt[64], vtxt[16], line[256]; \
  ntr = 0; hc_n = 0; hc_want = 0; mk_state(&u, pal, txt, vtxt); e = u; memcpy(pe, pal, sizeof pal)
#define CHECK_RANGE(k0, k1, call) \
  do { LR r = (call); spec_t s = spec(k0, k1, &e, pe); check_lr(s, r, &u, pal, &e, pe); } while (0)

void p_scan_swatch(void) { SETUP; CHECK_RANGE(0, 0, L_ui_session__scan_swatch(line, &u)); MP_END(); }
void p_scan_active_swatch(void) { SETUP; CHECK_RANGE(1, 1, L_ui_session__scan_active_swatch(line, &u)); MP_END(); }
void p_scan_group(void) { SETUP; CHECK_RANGE(2, 2, L_ui_session__scan_group(line, &u)); MP_END(); }
void p_scan_brush(void) { SETUP; CHECK_RANGE(3, 3, L_ui_session__scan_brush(line, &u)); MP_END(); }
void p_scan_scroll(void) { SETUP; CHECK_RANGE(4, 4, L_ui_session__scan_scroll(line, &u)); MP_END(); }
void p_scan_color(void) { SETUP; CHECK_RANGE(5, 5, L_ui_session__scan_color(line, &u)); MP_END(); }
void p_scan_slider_from(void) {
  SETUP;
  CHECK_RANGE(KSL, NKEY - 1, L_ui_session__scan_slider_from(line, 0, &u)); /* tek cagri yeri i = 0; i+1 ozyinelemesi 8 kez acilir */
  MP_END();
}
void p_scan_key(void) {
  SETUP;
  int k = nondet_int();
  MP_ASSUME_TYPE(k >= 0 && k <= KSL); /* LineKey: 9 kurucu, etiket = bildirim sirasi */
  CHECK_RANGE(k, k == KSL ? NKEY - 1 : k, L_ui_session__scan_key(line, TAG(k), &u));
  MP_END();
}
static void load_line_body(int lo, int hi) {
  SETUP;
  ff = nondet_int();
  MP_ASSUME_TYPE(ff >= lo && ff <= hi);
  ff_on = 1;
  int i = nondet_int(), n = nondet_int();
  MP_ASSUME_TYPE(i >= 0 && i < 4096 && n >= 0 && n <= i); /* {i,n:nat | n <= i; i < session_read_max} */
  R_ui_session__kind__body rp = {.atslab__kind = 2, .atslab__body = i};
  int m = session_load_line(rp, line, n, rb, &u);
  spec_t s = spec(0, NKEY - 1, &e, pe);
  int rej = !s.matched || s.code != 0;
  MP_CHECK(m == (rej ? n + 1 : n), "donus: ret var <-> n + 1, yoksa n");
  MP_CHECK(!rej || rb[n] == TAG(s.matched ? s.code : R_UNKNOWN), "ret tamponu n. yer = neden (eslesmeyen satir: UnknownLine)");
  MP_CHECK(rej || rb[n] == 0, "kabulde ret tamponu yazilmaz");
  MP_CHECK((n == 0 || rb[n - 1] == 0) && (n == 4095 || rb[n + 1] == 0), "ret tamponunun komsu yerleri (n-1, n+1) degismez");
  MP_CHECK(hc_n == hc_want, "hsv_to_rgb yalniz kabul edilen bg satirinda ve bir kez cagrilir");
  MP_CHECK(same_ui(&u, &e) && same_pal(pal, pe), "UiState: yalniz kabul edilen deger yazilir");
  MP_END();
}
void p_session_load_line_k0_2(void) { load_line_body(0, 2); }
void p_session_load_line_k3_5(void) { load_line_body(3, 5); }
void p_session_load_line_k6_9(void) { load_line_body(6, 9); }
void p_session_load_line_k10_13(void) { load_line_body(10, 13); }
void p_session_load_line_k14_15(void) { load_line_body(14, 15); }
void p_session_load_line_none(void) { load_line_body(NKEY, NKEY); }
