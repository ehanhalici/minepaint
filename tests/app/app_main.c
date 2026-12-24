/* tests/app/app_main.c
 * Olay dongusunun saf adimi icin basliksiz senaryo (tests/app/run.sh derler; ATS tarafi tests/app/app_trace.dats).
 *
 * X sunucusu, libX11, libGL ve canvas birimi BAGLANMAZ: saf adimin (src/window/step_pure.dats) cagirdigi kanitsiz
 * canvas islevleri (cv_on_wheel; arayuzun cv_set_brush_* / cv_apply_* / cv_get_brush_setting'i) burada kaydedicidir.
 * Senaryo cozulmus olaylari ve kabugun yanitlarini (bekleyen sayi, saat, kuyruga bakis) verir; her plan / model /
 * kayit satiri stdout'a yazilir ve tests/app/golden.txt ile bayt bayt karsilastirilir. Kapsam: cikis (Escape,
 * WM_DELETE_WINDOW), kayit politikasi (SavePolicy), pencere boyutu, kenar cubugu yonlendirmesi ve yuzen dugme,
 * fare/tekerlek/orta tus pan, bosluk tusu ve otomatik tekrar cifti, tablet basinci (kalem/silgi ucu, zaman asimi),
 * bekleyen olay sayisi (tavan ve negatif sayi), canvas retlerinin log satirlari, XI2 yuva durum makinesi (yeniden tarama
 * sinirlamasi), basinc normalizasyonu ve aralik disi X olayi (WevOutOfRange -> FollowRejectInput + ret satiri).
 * HiDPI olcegi (scale_checks): fiziksel -> mantiksal donusumler (app_scale_log_*) her q = 4..12 icin bagimsiz C
 * formuluyle tum aralikta ve q iken kare plani (dock fiziksel genisligi, mantiksal kenar/pencere) denetlenir; iz
 * ciktisina yazilmaz (q = 4 altin izi degismez), uyusmazlik stderr'e `FAIL` satiri yazar (run.sh tek satir bekler).
 * Son satir (stderr): `app_trace lines=N` (sizinti denetimi surec sonunda LeakSanitizer'dir).
 */
#include <stdio.h>
#include <stdint.h>

typedef void *AppBox;

void *apptest_new(void);
void apptest_free(void *b);
void apptest_model(void *b);
void apptest_event(void *b, int kind, int x, int y, int button, int held, int key, unsigned long key_time, int client,
                   double now, unsigned long xms, int cr, void *ca);
void apptest_peek(void *b, unsigned long release_time, int present, int is_press, int key, unsigned long key_time);
void apptest_tool(void *b, int eraser, float p, double now);
void apptest_pending(int raw);
void apptest_frame(void *b, double now);
void apptest_tick(void *b, double now);
int apptest_surface(void *b, int gone);
int apptest_save(void *b);
int apptest_drain_next(int i, int k, int consume);
void apptest_quit_save(int policy);
void apptest_rejects(int mask);
int apptest_slot_route(int s);
int apptest_rescan_unknown(int s);
int apptest_slot_after_clear(int s, int fresh);
int apptest_slot_with_pressure(int s);
float apptest_pressure(int evtype, double raw_val, double min_v, double max_v);
void apptest_scale_frame(int q);
int app_scale_log_pos(int x, int q);
int app_scale_log_local(int x, int q);
int app_scale_log_extent(int e, int q);
int app_scale_cover_extent(int e, int q);
float app_scale_log_xf(int x, int q);

#define DL(n) void n(void);
#include "app_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "app_dl.h"
#undef DL

static long g_lines;
static int g_mute; /* dock_checks: iz ciktisina yazilmaz */
#define OUT(...) (g_mute ? (void)0 : (void)(g_lines++, printf(__VA_ARGS__)))

/* --- Kodlar (app_trace.dats ile ayni) --- */
enum { K_CONFIGURE, K_CLIENT, K_KEYPRESS, K_KEYRELEASE, K_GENERIC, K_BPRESS, K_BRELEASE, K_MOTION, K_OTHER, K_FOCUSOUT };
enum { H_NONE, H_LEFT, H_MIDDLE, H_RIGHT };
enum { KEY_ESCAPE, KEY_SPACE, KEY_OTHER, KEY_UNDO, KEY_REDO };
enum { C_WMDELETE, C_OTHER, C_SAVE };
static const char *ACT[] = {"idle", "down", "move", "up", "undo", "redo", "tick"};
static const char *FOLLOW[] = {"none", "xi2", "peek_space", "reject_input"};
static const char *GESTURE[] = {"none", "pan", "paint", "erase"};
static const char *SLOT[] = {"unknown", "ignored", "mouse", "stylus", "eraser"};
static const char *ROUTE[] = {"rescan", "stylus", "eraser", "drop"};

/* --- ATS'in cagirdigi yazicilar --- */
/* Ozellik (S7, her senaryoda; ciktiya yazilmaz): bir vurus (boya/silgi jestinin Down'u ile Up'u arasi) icinde canvas'a
 * giden Move/Up/Tick zamani azalmaz. Ihlal stderr'e FAIL satiri yazar (run.sh tek ozet satiri bekler). */
static int g_in_stroke;
static double g_stroke_t;
static void stroke_time_check(int act, int gesture, double now) {
  if (act == 1) {
    g_in_stroke = (gesture == 2 || gesture == 3);
    g_stroke_t = now;
  } else if (g_in_stroke && (act == 2 || act == 3 || act == 6)) {
    if (now < g_stroke_t) fprintf(stderr, "FAIL vurus zamani geri gitti: %s %.9g < %.9g\n", ACT[act], now, g_stroke_t);
    g_stroke_t = now;
    if (act == 3) g_in_stroke = 0;
  }
}
void apptrace_plan(int act, float x, float y, int gesture, float pressure, double now, int follow) {
  stroke_time_check(act, gesture, now);
  if (act == 0)
    OUT("  plan canvas=idle follow=%s\n", FOLLOW[follow]);
  else
    OUT("  plan canvas=%s x=%.9g y=%.9g gesture=%s pressure=%.9g now=%.9g follow=%s\n", ACT[act], (double)x,
        (double)y, GESTURE[gesture], (double)pressure, now, FOLLOW[follow]);
}
void apptrace_model(int win_w, int win_h, int quit, int space, int cur_btn) {
  OUT("  model win=%dx%d phase=%s space=%s btn=%d\n", win_w, win_h, quit ? "quit" : "running", space ? "down" : "up",
      cur_btn);
}
void apptrace_peek(int consume) { OUT("  peek %s\n", consume ? "consume_paired_press" : "keep"); }
void apptrace_drain(int count, int rejected) { OUT("  drain count=%d %s\n", count, rejected ? "rejected" : "accepted"); }
void apptrace_frame(int sidebar, int canvas_w, int canvas_h, int win_w, int win_h, double ortho_w, double ortho_h,
                    float sidebar_x, float sidebar_w, float win_wf, double now, unsigned int sleep_usec, int continues) {
  OUT("  frame render=%s canvas=%dx%d viewport=%dx%d ortho=%.9gx%.9g sidebar_x=%.9g sidebar_w=%.9g win_wf=%.9g "
      "now=%.9g sleep_usec=%u continue=%d\n",
      sidebar ? "sidebar" : "floating_toggle", canvas_w, canvas_h, win_w, win_h, ortho_w, ortho_h, (double)sidebar_x,
      (double)sidebar_w, (double)win_wf, now, sleep_usec, continues);
}
void apptrace_quit(int write) { OUT("  quit %s\n", write ? "write_session" : "report_suppressed"); }
void apptrace_log(const char *line) { OUT("  log %s\n", line); }

/* --- HiDPI olcegi denetimleri (iz ciktisina yazilmaz) --- */
static long g_scale_checks, g_scale_fails;
static void scheck(int ok, const char *what, int q, long a, double b) {
  g_scale_checks++;
  if (!ok) {
    g_scale_fails++;
    if (g_scale_fails <= 5) fprintf(stderr, "FAIL olcek %s q=%d %ld %.9g\n", what, q, a, b);
  }
}
static int ref_log(long x, int q) { return x >= 0 ? (int)(x * 4 / q) : -(int)((-x) * 4 / q); }
static int g_scale_q;
void appscale_frame(int canvas_w, int canvas_x, float sidebar_x, float sidebar_w, float win_wf, float gear_x,
                    float ui_scale, int ui_w, int ui_h) {
  int q = g_scale_q, dock = 250 * q / 4;
  float sx = (float)((1000 - dock) * 4) / (float)q;
  scheck(canvas_w == 1000 - dock, "frame canvas_w (fiziksel)", q, canvas_w, 1000 - dock);
  scheck(canvas_x == 0, "frame canvas_x (sag dock)", q, canvas_x, 0);
  scheck(sidebar_x == sx, "frame sidebar_x (mantiksal)", q, (long)sidebar_x, sx);
  scheck(sidebar_w == 250.0f, "frame sidebar_w (mantiksal DOCK_W)", q, (long)sidebar_w, 250);
  scheck(win_wf == (float)((4000 + q - 1) / q), "frame win_wf (mantiksal, tavan)", q, (long)win_wf, (4000 + q - 1) / q);
  scheck(gear_x == sx + 178.0f, "frame gear_x (mantiksal)", q, (long)gear_x, sx + 178.0f);
  scheck(ui_scale == (float)q * 0.25f, "frame ui_scale", q, (long)(ui_scale * 4), q);
  /* F6: arayuz boyutu fiziksel boyutu orter (tavan): ui_h * q / 4 >= 600 (dock alt satira kadar boyar). */
  scheck(ui_w == (4000 + q - 1) / q && ui_h == (2400 + q - 1) / q, "frame ui_w x ui_h (tavan)", q, ui_w * 10000L + ui_h, 0);
  /* Cizim: dock'un fiziksel sol kenari = sidebar_x * q / 4 (tek yuvarlama; 1000 - dock'a esit). */
  scheck(sidebar_x * ui_scale == (float)(1000 - dock), "frame sidebar_x * olcek = fiziksel kenar", q,
         (long)(sidebar_x * ui_scale), 1000 - dock);
}
static void scale_checks(void) {
  int q;
  long x;
  for (q = 4; q <= 12; q++) {
    for (x = -65535; x <= 65535; x++) {
      scheck(app_scale_log_pos((int)x, q) == ref_log(x, q), "log_pos", q, x, app_scale_log_pos((int)x, q));
      if (x >= 0) scheck(app_scale_log_extent((int)x, q) == ref_log(x, q), "log_extent", q, x, app_scale_log_extent((int)x, q));
      if (x >= 0) scheck(app_scale_cover_extent((int)x, q) == (x * 4 + q - 1) / q, "cover_extent (tavan)", q, x,
                         app_scale_cover_extent((int)x, q));
      scheck(app_scale_log_xf((int)x, q) == (float)(x * 4) / (float)q, "log_xf", q, x, app_scale_log_xf((int)x, q));
    }
    for (x = -131070; x <= 131070; x += 7)
      scheck(app_scale_log_local((int)x, q) == ref_log(x, q), "log_local", q, x, app_scale_log_local((int)x, q));
    scheck(app_scale_log_local(131070, q) == ref_log(131070, q), "log_local uc", q, 131070, 0);
    scheck(app_scale_log_local(-131070, q) == ref_log(-131070, q), "log_local uc", q, -131070, 0);
    g_scale_q = q;
    apptest_scale_frame(q);
  }
  if (g_scale_fails) fprintf(stderr, "FAIL olcek denetimleri: %ld / %ld\n", g_scale_fails, g_scale_checks);
}

/* --- Kaydedici canvas (saf adimin ve arayuzun kanitsiz canvas cagrilari) --- */
static unsigned fb(float f) {
  union {
    float f;
    unsigned u;
  } v;
  v.f = f;
  return v.u;
}
void cv_on_wheel(int raw, int mx, int my, int dy, void *ca) {
  (void)ca;
  OUT("  cv_on_wheel %d %d %d %d\n", raw, mx, my, dy);
}
void cv_set_brush_color(int raw, float r, float g, float b, void *ca) {
  (void)ca;
  OUT("  cv_set_brush_color %d %08x %08x %08x\n", raw, fb(r), fb(g), fb(b));
}
/* Kaydedici firca: ayar tablosu (64 + 1). Firca uygulamasi 8 kaydirici ayarini kaydirici araliginda belirlenimli
 * degerlere kurar (katalog: grup ve indekse bagli; baslangic: aralik ortasi); okuma son yazilani verir (hic yazilmamis
 * ayar 0.5). Kaydirici ayar kimlikleri ve araliklari ui/sidebar_state.dats get_slider_info ile ayni. */
static float g_set[65];
static int g_set_known[65];
static const struct { int id; float lo, hi; } SL_SET[8] = {
  {3, -2.0f, 6.0f}, {0, 0.0f, 2.0f}, {4, 0.0f, 1.0f}, {18, 0.0f, 25.0f},
  {44, 0.0f, 1.0f}, {31, 0.0f, 10.0f}, {64, -1.8f, 1.8f}, {56, 1.0f, 10.0f}};
static void fake_brush(long g, int i, int startup) {
  int k;
  for (k = 0; k < 8; k++) {
    float f = startup ? 0.5f : (float)((g * 5 + i * 3 + k) % 7 + 1) / 9.0f;
    g_set[SL_SET[k].id] = SL_SET[k].lo + f * (SL_SET[k].hi - SL_SET[k].lo);
    g_set_known[SL_SET[k].id] = 1;
  }
}
void cv_set_brush_setting(int raw, int id, float v, void *ca) {
  (void)ca;
  OUT("  cv_set_brush_setting %d %d %08x\n", raw, id, fb(v));
  if (id >= 0 && id <= 64) g_set[id] = v, g_set_known[id] = 1;
}
void cv_apply_startup(int raw, void *ca) {
  (void)ca;
  OUT("  cv_apply_startup %d\n", raw);
  fake_brush(0, 0, 1);
}
void cv_apply_catalog_brush(int raw, void *g, int i, void *ca) {
  (void)ca;
  OUT("  cv_apply_catalog_brush %d %ld %d\n", raw, (long)(intptr_t)g, i);
  fake_brush((long)(intptr_t)g, i, 0);
}
float cv_get_brush_setting(int raw, int id, void *ca) {
  (void)ca;
  OUT("  cv_get_brush_setting %d %d\n", raw, id);
  return (id >= 0 && id <= 64 && g_set_known[id]) ? g_set[id] : 0.5f;
}

/* --- Oturum gidis-donusu yazicilari ve fiksturleri (app_trace.dats apptest_session_*) --- */
void apptrace_session_line(int i, const char *line) { OUT("  session %d %s", i, i >= 0 ? line : "(sigmadi)\n"); }
void apptrace_ui_state(int view, int sel_grp, int sel_found, int sel_at, int scroll, float r, float g, float b) {
  OUT("  ui view=%d sel=%s%d/%d scroll_rows=%d color=%.9g %.9g %.9g\n", view, sel_found ? "" : "none:", sel_grp, sel_at,
      scroll, (double)r, (double)g, (double)b);
}
void apptrace_ui_slider(int k, float v) { OUT("  ui slider %d %.9g (%08x)\n", k, (double)v, fb(v)); }
void apptrace_load_done(int rejects, int brush_not_in_group, int same) {
  OUT("  load rejects=%d brush_not_in_group=%d", rejects, brush_not_in_group);
  if (same >= 0) OUT(" same_as_saved=%d", same);
  OUT("\n");
}
/* Fikstur dosyalari (satir sonu '\n' dahil). 0: grup + firca, kaydirici satiri yok (F4: katalog degerleri kalir);
 * 1: eski `%.6f` bicimi (okunur); 2: grubun disinda firca (brush_not_in_group, baslangic fircasi). */
static const char *const FIX0[] = {"group 2\n", "brush 3\n", "scroll 4\n", NULL};
static const char *const FIX1[] = {"swatch 4 0.950000 0.200000 0.200000\n", "active_swatch 4\n", "group 1\n", "brush 5\n",
                                   "scroll 0\n", "color 0.100000 0.200000 0.300000\n", "size 2.500000\n",
                                   "opaque 0.730000\n", "twist 3.250000\n", "dock 0\n", "bg 0.000000 0.000000 0.070000\n", NULL};
static const char *const FIX2[] = {"group 0\n", "brush 30\n", "size 1.5\n", NULL};
static const char *const *const FIXTURES[] = {FIX0, FIX1, FIX2};
int appfix_get(int k, int i, char *line) {
  const char *const *f;
  if (k < 0 || k > 2) return 0;
  f = FIXTURES[k];
  for (int j = 0; j <= i; j++)
    if (f[j] == NULL) return 0;
  snprintf(line, 256, "%s", f[i]);
  return 1;
}
void apptest_session_roundtrip(void *b, int cr, void *ca);
void apptest_session_fixture(int k, int cr, void *ca);

/* %.9g -> sscanf %f (oturum satirlarinin bicimi) her sonlu float'u bit bit geri verir: tum isaret/us ve 2^12 adimli
 * mantislerle (2^21 desen) yogun tarama; uyusmazlik stderr'e FAIL (iz ciktisina yazilmaz). */
static void float_roundtrip_checks(void) {
  long fails = 0, n = 0;
  unsigned u;
  for (u = 0; u < 0xFFFFFFFFu - 2047u; u += 2048u) {
    union { unsigned u; float f; } a, c;
    char buf[64];
    a.u = u | (u >> 21 & 2047u);
    if ((a.u & 0x7F800000u) == 0x7F800000u) continue;
    snprintf(buf, sizeof buf, "%.9g", (double)a.f);
    if (sscanf(buf, "%f", &c.f) != 1 || c.u != a.u) {
      if (fails++ < 5) fprintf(stderr, "FAIL %%.9g gidis-donus %08x -> %s -> %08x\n", a.u, buf, c.u);
    }
    n++;
  }
  if (fails) fprintf(stderr, "FAIL %%.9g gidis-donus: %ld / %ld\n", fails, n);
}

/* --- Senaryo yardimcilari --- */
static void *g_b;
static double g_now = 10.0;
enum { CR = 0 };

static void ev(const char *what, int kind, int x, int y, int button, int held, int key, unsigned long t, int client) {
  OUT("event %s\n", what);
  /* X sunucu olay zamani (ms): saatten ayri bir taban; ayni 10 ms adimi */
  apptest_event(g_b, kind, x, y, button, held, key, t, client, g_now, 1000000UL + (unsigned long)((g_now - 10.0) * 1000.0 + 0.5), CR, NULL);
}
/* Kuyrukta gec okunan hareket: X zamani saatten `back_ms` geride (olay olustuktan sonra kareler gecti). */
static void motion_late(int x, int y, int held, unsigned long back_ms) {
  OUT("event motion (X zamani %lu ms geride)\n", back_ms);
  apptest_event(g_b, K_MOTION, x, y, 0, held, KEY_OTHER, 0, C_OTHER, g_now,
                1000000UL + (unsigned long)((g_now - 10.0) * 1000.0 + 0.5) - back_ms, CR, NULL);
}
static void press(int x, int y, int b) { ev("button_press", K_BPRESS, x, y, b, H_NONE, KEY_OTHER, 0, C_OTHER); }
static void release(int x, int y, int b) { ev("button_release", K_BRELEASE, x, y, b, H_NONE, KEY_OTHER, 0, C_OTHER); }
static void motion(int x, int y, int held) { ev("motion", K_MOTION, x, y, 0, held, KEY_OTHER, 0, C_OTHER); }
static void key(int kind, int k, unsigned long t) { ev(kind == K_KEYPRESS ? "key_press" : "key_release", kind, 0, 0, 0, H_NONE, k, t, C_OTHER); }
static void frame(void) {
  OUT("frame\n");
  apptest_frame(g_b, g_now);
}
static void section(const char *s) { OUT("== %s\n", s); }

/* --- Dock onbellegi karari (iz ciktisina yazilmaz): her arayuz degisikliginden sonraki ilk kare yeniden kurar (1),
 * ardindan gelen kare kopyalar (2); arayuzu degistirmeyen olay (tuval vurusu, ayarlar penceresi, kenar cubugu
 * kapat/ac) kopyayi bozmaz. 3 = kenar cubugu kapali (dock cizilmez). Kodlar app_trace.dats apptest_dock. */
int apptest_dock(void *b, double now);
void apptest_dock_scale(void *b, int q);
void apptest_dock_pal(void *b, float v);
static long g_dock_checks, g_dock_fails;
static void dcheck(const char *what, int want) {
  int got = apptest_dock(g_b, g_now);
  g_dock_checks++;
  if (got != want) {
    g_dock_fails++;
    fprintf(stderr, "FAIL dock onbellegi %s: karar %d, beklenen %d\n", what, got, want);
  }
}
/* Degisiklik: once yeniden kurulum, sonra kopya. */
static void dchange(const char *what) {
  dcheck(what, 1);
  dcheck(what, 2);
}
/* Cizim yuzeyi gittiyse uygulama ayni karede durur ve bir daha surmez; yasiyorsa suren uygulama surer. */
static void surface_checks(void) {
  void *b = apptest_new();
  /* Oturum sorusu (ClientSave): istek bir kez okunur, program surer. */
  if (apptest_save(b) != 0) fprintf(stderr, "FAIL istenmeden kayit\n");
  if (apptest_surface(b, 0) != 1 || apptest_surface(b, 1) != 0 || apptest_surface(b, 0) != 0) fprintf(stderr, "FAIL yuzeyin omru\n");
  apptest_free(b);
}
static void dock_checks(void) {
  g_mute = 1;
  g_b = apptest_new();
  ev("configure", K_CONFIGURE, 1000, 600, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  dchange("ilk kare");
  dcheck("bos kare", 2);
  press(300, 300, 1); /* tuval vurusu */
  motion(340, 320, H_LEFT);
  release(340, 320, 1);
  dcheck("tuval vurusu", 2);
  press(900, 286, 1); /* BOYUT kaydiricisi */
  motion(930, 286, H_LEFT);
  dcheck("kaydirici surukleme (basma + hareket)", 1);
  motion(950, 286, H_LEFT);
  dchange("kaydirici surukleme (hareket)");
  release(950, 286, 1);
  dcheck("kaydirici birakma", 2);
  press(870, 123, 1); /* ton cubugu */
  release(870, 123, 1);
  dchange("ton cubugu");
  press(830, 238, 1); /* hex alani: duzenleme */
  release(830, 238, 1);
  dchange("hex alani duzenleme");
  press(300, 300, 3); /* baska yere tiklama: duzenleme biter */
  release(300, 300, 3);
  dchange("hex duzenleme birakma");
  press(900, 580, 1); /* Deevad sekmesi */
  release(900, 580, 1);
  dchange("sekme");
  press(975, 25, 1); /* kenar cubugunu kapat */
  release(975, 25, 1);
  dcheck("kenar cubugu kapali", 3);
  g_now += 1.0;
  motion(995, 20, H_NONE);
  press(990, 20, 1); /* yuzen dugme: ac */
  release(990, 20, 1);
  dcheck("kenar cubugu yeniden acik (doku gecerli)", 2);
  press(942, 22, 1); /* ayar dugmesi: ayarlar penceresi */
  release(942, 22, 1);
  dcheck("ayarlar acik", 2);
  press(625, 226, 1); /* PANEL KONUMU: SOL */
  release(625, 226, 1);
  dchange("dock sola");
  press(723, 172, 1); /* KAPAT */
  release(723, 172, 1);
  dcheck("ayarlar kapali", 2);
  /* Boyut degisince: surucunun tamponu eski boydadir, o kare kopya alinmaz ve eskisi kullanilmaz; sonraki karede yeniden kurulur. */
  ev("configure", K_CONFIGURE, 1000, 900, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  dcheck("pencere boyutu: ilk kare kopyasiz", 0);
  dchange("pencere boyutu: sonraki kare");
  ev("configure", K_CONFIGURE, 1000, 900, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  dcheck("tasinan pencere kopyayi bozmaz", 2);
  /* Tek karede gidip donen boyut: anahtar aynidir ama kopya eski tampondan olabilir. */
  ev("configure", K_CONFIGURE, 1000, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  ev("configure", K_CONFIGURE, 1000, 900, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  dcheck("gidip donen boyut: ilk kare kopyasiz", 0);
  dchange("gidip donen boyut: sonraki kare");
  ev("wheel_in_list", K_BPRESS, 125, 750, 5, H_NONE, KEY_OTHER, 0, C_OTHER);
  dchange("liste kaydirma");
  apptest_dock_pal(g_b, 0.123f);
  dchange("palet girdisi");
  apptest_dock_scale(g_b, 8);
  dchange("olcek q = 8");
  ev("configure_narrow", K_CONFIGURE, 300, 400, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  dcheck("dar pencere (dock sigmaz)", 0);
  dcheck("dar pencere (dock sigmaz)", 0);
  apptest_free(g_b);
  g_b = NULL;
  g_mute = 0;
  if (g_dock_fails) fprintf(stderr, "FAIL dock onbellegi denetimleri: %ld / %ld\n", g_dock_fails, g_dock_checks);
}

/* Tek aygit yuvasinin XI2 olaylari: in_list = yeniden tarama aygiti listede (kalem olarak) bulur mu. Yol RouteRescan
   ise BIR tazeleme simule edilir (sayilir); hala bilinmiyorsa yuva Ignored olur ve log satiri sayilir. */
static int g_slot, g_rescans, g_unknown_logs;
static void xi2_event(const char *what, int in_list) {
  int route = apptest_slot_route(g_slot);
  if (route == 0) {
    g_rescans++;
    g_slot = apptest_slot_after_clear(g_slot, 0);
    if (in_list) g_slot = 3; /* tarama aygiti kalem olarak buldu */
    if (apptest_rescan_unknown(g_slot)) {
      g_slot = 1; /* DevIgnored */
      g_unknown_logs++;
    }
    route = apptest_slot_route(g_slot);
  }
  OUT("xi2 %s route=%s slot=%s rescans=%d unknown_logs=%d\n", what, ROUTE[route], SLOT[g_slot], g_rescans,
      g_unknown_logs);
}
static void xi2_scan(const char *what, int fresh, int in_list) {
  g_slot = apptest_slot_after_clear(g_slot, fresh);
  if (in_list) g_slot = 3;
  OUT("xi2 scan %s slot=%s\n", what, SLOT[g_slot]);
}

int main(void) {
#define DL(n) n();
#include "app_dl.h"
#undef DL
  section("bekleyen olay sayisi");
  apptest_pending(3);
  apptest_pending(0);
  apptest_pending(-1);
  apptest_pending(4096);
  apptest_pending(100000);

  section("baslangic ve pencere boyutu");
  g_b = apptest_new();
  apptest_model(g_b);
  frame();
  ev("configure", K_CONFIGURE, 1200, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  frame();
  ev("configure_narrow", K_CONFIGURE, 200, 400, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  frame();
  ev("configure", K_CONFIGURE, 1200, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);

  section("fare vurusu (basincsiz)");
  press(100, 120, 1);
  g_now += 0.01;
  motion(130, 140, H_LEFT);
  release(130, 140, 1);
  motion(140, 150, H_NONE);

  section("tablet: kalem basinci, silgi ucu, zaman asimi");
  g_now = 20.0;
  apptest_tool(g_b, 0, 0.42f, g_now);
  press(200, 200, 1);
  g_now += 0.01;
  apptest_tool(g_b, 0, 0.66f, g_now);
  motion(210, 205, H_LEFT);
  release(210, 205, 1);
  apptest_tool(g_b, 1, 0.3f, g_now);
  press(220, 220, 1);
  motion(230, 225, H_LEFT);
  release(230, 225, 1);
  apptest_tool(g_b, 0, 0.005f, g_now);
  press(240, 240, 1);
  release(240, 240, 1);
  apptest_tool(g_b, 0, 1.7f, g_now);
  press(250, 250, 1);
  release(250, 250, 1);
  g_now += 0.6;
  press(260, 260, 1);
  release(260, 260, 1);

  section("tekerlek ve orta tus pan");
  press(300, 300, 4);
  press(300, 300, 5);
  release(300, 300, 4);
  press(310, 310, 2);
  motion(320, 330, H_MIDDLE);
  release(320, 330, 1);
  release(320, 330, 2);
  press(330, 330, 3);
  motion(340, 340, H_RIGHT);
  release(340, 340, 3);

  section("bosluk tusu ve otomatik tekrar cifti");
  key(K_KEYPRESS, KEY_SPACE, 1000);
  press(400, 400, 1);
  motion(410, 410, H_LEFT);
  release(410, 410, 1);
  key(K_KEYRELEASE, KEY_SPACE, 1050);
  OUT("peek paired (ayni zaman, bosluk basmasi)\n");
  apptest_peek(g_b, 1050, 1, 1, KEY_SPACE, 1050);
  key(K_KEYRELEASE, KEY_SPACE, 1100);
  OUT("peek farkli zaman\n");
  apptest_peek(g_b, 1100, 1, 1, KEY_SPACE, 1101);
  key(K_KEYPRESS, KEY_SPACE, 1200);
  key(K_KEYRELEASE, KEY_SPACE, 1300);
  OUT("peek kuyruk bos\n");
  apptest_peek(g_b, 1300, 0, 0, KEY_OTHER, 0);
  key(K_KEYPRESS, KEY_SPACE, 1400);
  key(K_KEYRELEASE, KEY_SPACE, 1500);
  OUT("peek baska tus\n");
  apptest_peek(g_b, 1500, 1, 1, KEY_OTHER, 1500);
  key(K_KEYPRESS, KEY_OTHER, 1600);
  key(K_KEYRELEASE, KEY_OTHER, 1700);

  section("kenar cubugu yonlendirmesi ve yuzen dugme");
  frame();
  press(1100, 355, 1); /* kenar cubugu (x >= 950): kaydirici */
  motion(1120, 355, H_LEFT);
  release(1120, 330, 1);
  ev("wheel_in_sidebar", K_BPRESS, 1000, 560, 5, H_NONE, KEY_OTHER, 0, C_OTHER);
  press(1175, 25, 1); /* kenar cubugunu kapat */
  release(1175, 25, 1);
  frame();
  press(1100, 330, 1); /* kenar cubugu kapali: tuval */
  release(1100, 330, 1);
  g_now += 1.0;
  motion(1195, 20, H_NONE); /* kenar uzerinde gezinme */
  frame();
  press(1190, 20, 1); /* yuzen dugme: kenar cubugunu ac */
  release(1190, 20, 1);
  frame();

  section("xi2 cerezi ve diger olaylar");
  ev("generic", K_GENERIC, 0, 0, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  ev("other", K_OTHER, 0, 0, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  ev("client_other", K_CLIENT, 0, 0, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  frame();

  section("cikis: WM_DELETE_WINDOW");
  ev("client_wm_delete", K_CLIENT, 0, 0, 0, H_NONE, KEY_OTHER, 0, C_WMDELETE);
  frame();
  apptest_free(g_b);

  section("cikis: Escape");
  g_b = apptest_new();
  key(K_KEYPRESS, KEY_ESCAPE, 5);
  frame();
  apptest_free(g_b);
  g_b = NULL;

  section("cikista kayit politikasi");
  OUT("policy save_allowed\n");
  apptest_quit_save(0);
  OUT("policy load_failed\n");
  apptest_quit_save(1);
  OUT("policy load_truncated\n");
  apptest_quit_save(2);

  section("kare retleri (kare sonrasi log)");
  {
    static const int masks[] = {0, 1, 4, 8, 16, 32, 63};
    unsigned k;
    for (k = 0; k < sizeof masks / sizeof masks[0]; k++) {
      OUT("rejects mask=%d (1 dab_limit, 4 canvas_input, 8 sidebar_panel, 16 sidebar_wheel, 32 sidebar_text)\n",
          masks[k]);
      apptest_rejects(masks[k]);
    }
  }

  section("xi2 yeniden tarama sinirlamasi");
  g_slot = 0;
  xi2_scan("kurulum (aygit listede yok)", 1, 0);
  xi2_event("bilinmeyen kimlik 1. olay", 0);
  xi2_event("ayni kimlik 2. olay", 0);
  xi2_event("ayni kimlik 3. olay", 0);
  xi2_scan("XI_DeviceChanged (isaret korunur)", 0, 0);
  xi2_event("DeviceChanged sonrasi", 0);
  xi2_scan("XI_HierarchyChanged (isaret silinir)", 1, 0);
  xi2_event("Hierarchy sonrasi 1. olay (aygit takildi)", 1);
  xi2_event("Hierarchy sonrasi 2. olay", 1);
  OUT("xi2 slot_with_pressure mouse=%s unknown=%s eraser=%s\n", SLOT[apptest_slot_with_pressure(2)],
      SLOT[apptest_slot_with_pressure(0)], SLOT[apptest_slot_with_pressure(4)]);

  section("xi2 basinc normalizasyonu");
  OUT("xi2 pressure motion 512/[0,1024]=%.9g press 10/[0,1024]=%.9g motion 10/[0,1024]=%.9g\n",
      (double)apptest_pressure(17, 512.0, 0.0, 1024.0), (double)apptest_pressure(15, 10.0, 0.0, 1024.0),
      (double)apptest_pressure(17, 10.0, 0.0, 1024.0));
  OUT("xi2 pressure over 2000/[0,1024]=%.9g under -5/[0,1024]=%.9g empty_range 5.5/[5,5]=%.9g\n",
      (double)apptest_pressure(17, 2000.0, 0.0, 1024.0), (double)apptest_pressure(17, -5.0, 0.0, 1024.0),
      (double)apptest_pressure(17, 5.5, 5.0, 5.0));

  /* Aralik disi X olayi: kabugun decode_xevent'i gibi ayristirilir (konum |x| > 65535, boyut > 65535 ya da < 0):
     olay WevOutOfRange olur, saf adim onu uygulamaz (canvas=idle, model degismez) ve takip FollowRejectInput'tur;
     kabuk tek satir loglar (window/events.dats perform_follow). */
  section("aralik disi X olayi (XevOutOfRange)");
  g_b = apptest_new();
  ev("configure", K_CONFIGURE, 1200, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  motion(70000, 10, H_NONE);
  press(10, -70000, 1);
  release(65536, 65536, 1);
  ev("configure_out_of_range", K_CONFIGURE, 70000, 600, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  ev("configure_negative", K_CONFIGURE, 800, -1, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  press(100, 120, 1); /* aralik icindeki olay normal islenir */
  frame();
  apptest_free(g_b);
  g_b = NULL;

  /* Geri al / ileri al tuslari (SONA eklenir: onceki cikti bu ciktinin bayt bayt on ekidir). Burada olaylar kabugun
     kod cozumunden SONRAKI KeyName olarak verilir (KEY_UNDO = Ctrl+z, KEY_REDO = Ctrl+Shift+z); XKeyEvent.state
     bitlerinin (ControlMask / ShiftMask, Mod2 = NumLock'un yok sayilmasi) cozumu window/events.dats key_name_of'tadir
     (kabuk birimi, bu testte derlenmez): onu yalniz scripts/app_smoke.sh (xdotool ctrl+z) kapsar. */
  section("geri al / ileri al tuslari (Ctrl+Z, Ctrl+Shift+Z)");
  g_b = apptest_new();
  ev("configure", K_CONFIGURE, 1200, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  OUT("Ctrl+Z: geri al\n");
  key(K_KEYPRESS, KEY_UNDO, 2000);
  OUT("Ctrl+Shift+Z: ileri al\n");
  key(K_KEYPRESS, KEY_REDO, 2010);
  OUT("Control'suz z: KeyOtherName, eylem yok\n");
  key(K_KEYPRESS, KEY_OTHER, 2020);
  OUT("tus birakma: eylem yok\n");
  key(K_KEYRELEASE, KEY_UNDO, 2030);
  key(K_KEYRELEASE, KEY_REDO, 2040);
  OUT("sol dugme basili: Ctrl+Z ve Ctrl+Shift+Z yok sayilir\n");
  press(100, 120, 1);
  key(K_KEYPRESS, KEY_UNDO, 2050);
  key(K_KEYPRESS, KEY_REDO, 2060);
  motion(110, 125, H_LEFT);
  release(110, 125, 1);
  OUT("dugme birakildi: Ctrl+Z yeniden calisir\n");
  key(K_KEYPRESS, KEY_UNDO, 2070);
  OUT("orta ve sag dugme basili: yok sayilir\n");
  press(120, 130, 2);
  key(K_KEYPRESS, KEY_UNDO, 2080);
  release(120, 130, 2);
  press(130, 140, 3);
  key(K_KEYPRESS, KEY_REDO, 2090);
  release(130, 140, 3);
  key(K_KEYPRESS, KEY_REDO, 2100);
  frame();
  apptest_free(g_b);
  g_b = NULL;

  /* Bekleme tiki (SONA eklenir: onceki cikti bu ciktinin bayt bayt on ekidir). Saat (g_now) ve X olay zamani iki ayri
     taban: olay zamani 1000000 ms + (g_now - 10) * 1000. Tik zamani = son hareketin X zamani + (kare saati - o
     olay okundugundaki saat). Hareketli karede tik yok; vurus yokken, panken ve silgi (sag tus) vurusunda davranis. */
  section("bekleme tiki (app_tick_plan)");
  g_b = apptest_new();
  ev("configure", K_CONFIGURE, 1200, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  OUT("vurus yok: tik yok\n");
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  OUT("sol basma: o karede tik yok (basma kare bayragini kurar)\n");
  g_now += 0.040;
  press(100, 120, 1);
  apptest_tick(g_b, g_now);
  OUT("esik: son olaydan 10 ms ve 29 ms sonra tik yok, 30 ms ve sonrasi var (HOLD_TICK_AFTER = 0.030 s, saat)\n");
  g_now += 0.010;
  apptest_tick(g_b, g_now);
  g_now += 0.019;
  apptest_tick(g_b, g_now);
  g_now += 0.001;
  apptest_tick(g_b, g_now);
  OUT("hareketsiz kareler: esikten sonra her karede tik, zaman = son olay zamani + gecen saat\n");
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  g_now += 0.045;
  apptest_tick(g_b, g_now);
  OUT("hareket: o karede ve 10 ms sonraki karede tik yok, 40 ms sonra var (zaman cifti yenilenir)\n");
  g_now += 0.040;
  motion(140, 160, H_LEFT);
  apptest_tick(g_b, g_now);
  g_now += 0.010;
  apptest_tick(g_b, g_now);
  g_now += 0.030;
  apptest_tick(g_b, g_now);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  OUT("saat geri gider: bekleme esigi saglanmaz, tik yok\n");
  apptest_tick(g_b, g_now - 0.5);
  OUT("vurus ortasinda bosluk: jest degismez (vurus), hareket vurus hareketidir ve zaman ciftini yeniler\n");
  g_now += 0.040;
  key(K_KEYPRESS, KEY_SPACE, 3000);
  motion(150, 170, H_LEFT);
  apptest_tick(g_b, g_now);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  OUT("birakma: tik biter\n");
  g_now += 0.040;
  release(150, 170, 1);
  key(K_KEYRELEASE, KEY_SPACE, 3010);
  apptest_peek(g_b, 3010, 0, 0, KEY_OTHER, 0);
  apptest_tick(g_b, g_now);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  OUT("orta tus (pan) basili: tik yok\n");
  press(160, 180, 2);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  release(160, 180, 2);
  OUT("sag tus (silgi) vurusu: tik var\n");
  g_now += 0.040;
  press(170, 190, 3);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  release(170, 190, 3);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  OUT("kenar cubugunda basma: canvas vurusu yok, tik yok\n");
  press(1150, 100, 1);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  release(1150, 100, 1);
  frame();
  apptest_free(g_b);
  g_b = NULL;

  /* Jest basmada sabit (S1, S2, S3; SONA eklenir: onceki cikti bu ciktinin bayt bayt on ekidir). Jest (pan / boya /
     silgi) gercek tus (1, 2, 3) basildiginda bir kez secilir ve o tus birakilana ya da odak kaybina dek degismez. */
  section("jest basmada sabit: bosluk, ikinci tus, tuvale gitmeyen tuslar, odak kaybi");
  g_b = apptest_new();
  ev("configure", K_CONFIGURE, 1200, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  OUT("vurus ortasinda bosluk: hareket vurus olarak kalir (kamera ziplamaz), birakma vurusu bitirir\n");
  g_now += 0.01;
  press(500, 500, 1);
  key(K_KEYPRESS, KEY_SPACE, 4000);
  g_now += 0.01;
  motion(501, 500, H_LEFT);
  g_now += 0.01;
  release(501, 500, 1);
  OUT("bosluk hala basili: SONRAKI basma pan, bosluk pan ortasinda birakilsa da pan surer\n");
  g_now += 0.01;
  press(520, 500, 1);
  g_now += 0.01;
  motion(530, 505, H_LEFT);
  key(K_KEYRELEASE, KEY_SPACE, 4100);
  apptest_peek(g_b, 4100, 0, 0, KEY_OTHER, 0);
  g_now += 0.01;
  motion(540, 510, H_LEFT);
  g_now += 0.01;
  release(540, 510, 1);
  OUT("vurus ortasinda ikinci tus (sag, orta): yok sayilir; yalniz jesti baslatan tusun birakmasi bitirir\n");
  g_now += 0.01;
  press(600, 300, 1);
  press(600, 300, 3);
  press(600, 300, 2);
  g_now += 0.01;
  motion(610, 300, H_LEFT);
  release(610, 300, 3);
  release(610, 300, 2);
  g_now += 0.01;
  release(612, 300, 1);
  OUT("tuvale gitmeyen tuslar: basparmak 8/9 surukleme ve yatay tekerlek 6/7 vurus baslatmaz\n");
  g_now += 0.01;
  press(300, 300, 8);
  g_now += 0.01;
  motion(340, 320, H_NONE);
  release(340, 320, 8);
  press(300, 300, 9);
  release(300, 300, 9);
  press(300, 300, 6);
  release(300, 300, 6);
  press(300, 300, 7);
  release(300, 300, 7);
  press(300, 300, 0);
  release(300, 300, 0);
  OUT("odak kaybi vurus ortasinda: vurus son konumunda ve son zamaninda biter, bosluk kalkar; gec gelen birakma yok sayilir\n");
  g_now += 0.01;
  press(700, 400, 3);
  key(K_KEYPRESS, KEY_SPACE, 4200);
  key(K_KEYPRESS, KEY_UNDO, 4210);
  g_now += 0.01;
  motion(710, 405, H_RIGHT);
  g_now += 0.05;
  ev("focus_out", K_FOCUSOUT, 0, 0, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  apptest_tick(g_b, g_now);
  g_now += 0.01;
  release(720, 410, 3);
  key(K_KEYPRESS, KEY_UNDO, 4220);
  OUT("odak kaybi jest yokken: yalniz bosluk kalkar\n");
  key(K_KEYPRESS, KEY_SPACE, 4300);
  ev("focus_out", K_FOCUSOUT, 0, 0, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  OUT("odak kaybi pan ortasinda: pan biter\n");
  press(720, 410, 2);
  g_now += 0.01;
  motion(730, 420, H_MIDDLE);
  ev("focus_out", K_FOCUSOUT, 0, 0, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  release(730, 420, 2);
  frame();
  apptest_free(g_b);
  g_b = NULL;

  /* Zaman tabanlari (S7, S10; SONA eklenir). */
  section("vurus zamani azalmaz: tikten sonra kuyrukta gec okunan hareket ve birakma");
  g_b = apptest_new();
  ev("configure", K_CONFIGURE, 1200, 700, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  g_now += 0.010;
  press(300, 300, 1);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  g_now += 0.040;
  apptest_tick(g_b, g_now);
  OUT("hareket ve birakmanin X zamani son tikten once: tik zamanina yukseltilir\n");
  motion_late(310, 305, H_LEFT, 60);
  ev("button_release", K_BRELEASE, 310, 305, 1, H_NONE, KEY_OTHER, 0, C_OTHER);
  OUT("saat geri gider: tik yok, sonraki hareket kendi zamaniyla\n");
  g_now += 0.010;
  press(400, 400, 1);
  g_now -= 1.0;
  apptest_tick(g_b, g_now);
  g_now += 1.050;
  motion(410, 400, H_LEFT);
  release(410, 400, 1);
  apptest_free(g_b);
  g_b = NULL;
  section("bosaltma adimi: peek tuketimi sayilir (k = 4)");
  OUT("i=0 keep -> %d, i=0 consume -> %d, i=2 consume -> %d, i=3 consume -> %d, i=3 keep -> %d\n",
      apptest_drain_next(0, 4, 0), apptest_drain_next(0, 4, 1), apptest_drain_next(2, 4, 1),
      apptest_drain_next(3, 4, 1), apptest_drain_next(3, 4, 0));

  section("oturum gidis-donusu: secili firca grubuyla (F1), okunmayan kaydirici (F4), %.9g (F11)");
  g_b = apptest_new();
  ev("configure", K_CONFIGURE, 1000, 800, 0, H_NONE, KEY_OTHER, 0, C_OTHER);
  OUT("Klasik sekmesi, 4. firca (#3), BOYUT kaydiricisi, sonra Deevad sekmesi (secim Klasik #3 kalir, karo vurgusu yok)\n");
  press(826, 580, 1); /* sekme 1: Klasik */
  release(826, 580, 1);
  press(937, 649, 1); /* karo 3 (satir 0, sutun 3) */
  release(937, 649, 1);
  press(900, 286, 1); /* BOYUT kaydiricisi */
  release(900, 286, 1);
  press(881, 580, 1); /* sekme 2: Deevad */
  release(881, 580, 1);
  OUT("kaydet -> yukle: grup = secimin grubu (Klasik), firca 3, kaydiricilar kaydedilen degerler (karma firca yok)\n");
  apptest_session_roundtrip(g_b, CR, NULL);
  OUT("Deevad'da firca 1 secilir: secim ve gorunen sekme ayni grup\n");
  press(829, 649, 1); /* karo 1 */
  release(829, 649, 1);
  apptest_session_roundtrip(g_b, CR, NULL);
  apptest_free(g_b);
  g_b = NULL;
  OUT("fikstur 0: kaydirici satiri yok -> katalog fircasinin degerleri (UI varsayilani fircayi ezmez)\n");
  apptest_session_fixture(0, CR, NULL);
  OUT("fikstur 1: eski %%.6f bicimi okunur\n");
  apptest_session_fixture(1, CR, NULL);
  OUT("fikstur 2: grubun disinda firca -> baslangic fircasi, okunan BOYUT yazilir\n");
  apptest_session_fixture(2, CR, NULL);

  float_roundtrip_checks();
  scale_checks();
  dock_checks();
  surface_checks();
  fflush(stdout);
  fprintf(stderr, "app_trace lines=%ld\n", g_lines);
  return 0;
}
