/* tests/os/session_main.c: gercek oturum kaydi ve yuklemesi (window/effects.dats, ui/session.dats) sahte isletim sisteminde.
 *   - her dosya cagrisina TEK TEK ve her IKI cagriya birden hata verilir (butun ikililer): kayit basarisizsa eski dosya bayt
 *     bayt durur ve nedeni tek satir loglanir, basariliysa yeni dosya tamdir;
 *   - HER cagridan sonra guc kesilseydi kalacak olan (diske inmis icerik) ya eski ya yeni dosyanin tamamidir;
 *   - okuma: gidis-donus, her satirda okuma hatasi, ayar dizini yok.
 * Canvas BAGLANMAZ: arayuzun canvas cagrilari burada yalniz firca ayarlarini saklar. Son satir (stderr): `os_session: total=N fail=0`. */
#include "fake/fake_fs.h"
#include <stdint.h>
#include <stdio.h>
#include <string.h>

void *ostest_new(void);
void ostest_free(void *b);
void ostest_color(void *b, float c);
void ostest_save(void *b);
int ostest_load(void *b, int cr, void *ca);

void cv_on_wheel(int c, int mx, int my, int dy, void *ca) { (void)c, (void)mx, (void)my, (void)dy, (void)ca; }
void cv_set_brush_color(int c, float r, float g, float b, void *ca) { (void)c, (void)r, (void)g, (void)b, (void)ca; }
static float setting[65]; /* firca ayarlari: yazilan geri okunur */
void cv_set_brush_setting(int c, int id, float v, void *ca) { (void)c, (void)ca, setting[id] = v; }
void cv_apply_startup(int c, void *ca) { (void)c, (void)ca; }
void cv_apply_catalog_brush(int c, void *g, int i, void *ca) { (void)c, (void)g, (void)i, (void)ca; }
float cv_get_brush_setting(int c, int id, void *ca) { (void)c, (void)ca; return setting[id]; }

#define DL(n) void n(void);
#include "os_dl.h"
#undef DL
#define DL(n) int n##flag = 0;
#include "os_dl.h"
#undef DL

#define CONF "C:\\Users\\x\\AppData\\Roaming\\MinePaint\\session.conf"
#define TMP CONF ".tmp"
static long total, bad;
static fk_text before, after; /* eski ve yeni oturum dosyasi */
static int torn;

static void check(int ok, const char *what, int a, int b) {
  total++;
  if (!ok && ++bad <= 20) fprintf(stderr, "FAIL %s (cagri %d, %d): %s", what, a, b, fk_logged[0] ? fk_logged : "-\n");
}
static int same(const fk_text *a, const fk_text *b) { return a->there == b->there && a->len == b->len && memcmp(a->s, b->s, (size_t)a->len) == 0; }
static int lines(const char *s) { int n = 0; for (; *s; s++) n += *s == '\n'; return n; }
static void power_cut(void) {
  fk_text d = fk_durable(CONF);
  if (!same(&d, &before) && !same(&d, &after)) torn++;
}
/* Basarisiz ilk cagrinin beklenen nedeni; kaydi bozmayan cagrilar icin NULL. */
static const char *reason(int kind) {
  switch (kind) {
  case FK_OPEN_W: return "open_tmp_failed";
  case FK_PUT: return "write_failed";
  case FK_SYNC: return "sync_failed";
  case FK_CLOSE: return "write_failed";
  case FK_REPLACE: return "rename_failed";
  default: return NULL;
  }
}

/* Once `before` diskte (yoksa hic dosya yok); a. ve b. cagri basarisiz. */
static void save_with(void *box, int a, int b, int existed) {
  fk_wipe();
  if (existed) fk_store(CONF, before.s);
  fk_fail_a = a, fk_fail_b = b, torn = 0, fk_after = power_cut;
  ostest_save(box);
  fk_after = NULL;
  fk_text now = fk_live(CONF), tmp = fk_live(TMP);
  const char *why = NULL;
  int removed = 1;
  for (int k = 0; k < fk_calls; k++) {
    int hit = k == a || k == b;
    if (hit && !why) why = reason(fk_kind[k]);
    if (hit && fk_kind[k] == FK_REMOVE) removed = 0;
  }
  if (!existed && (a == 0 || b == 0)) why = "open_tmp_failed"; /* dizin olusamadi */
  check(torn == 0, "guc kesintisinde yarim dosya", a, b);
  check(fk_opened == 0, "acik tutamac kaldi", a, b);
  check(same(&now, why ? &before : &after), why ? "eski dosya bozuldu" : "yeni dosya eksik", a, b);
  check(why ? lines(fk_logged) == 1 && strstr(fk_logged, why) != NULL : fk_logged[0] == 0, "gunluk", a, b);
  check(!removed || !tmp.there, "gecici dosya kaldi", a, b);
}

int main(void) {
#define DL(n) n();
#include "os_dl.h"
#undef DL
  static const fk_text none;
  void *box = ostest_new();

  /* Ilk calisma: dosya yok, gunluk yok. */
  fk_wipe();
  check(ostest_load(box, 0, NULL) == 0 && fk_logged[0] == 0, "ilk calisma", 0, 0);
  before = none;
  ostest_color(box, 0.25f);
  ostest_save(box);
  after = fk_live(CONF);
  int calls = fk_calls - 1; /* yukleme denemesi haric */
  check(after.there && lines(after.s) == 27 && fk_logged[0] == 0, "ilk kayit", 0, 0);
  for (int a = -1; a < calls; a++) save_with(box, a, -1, 0);

  /* Var olan dosyanin uzerine; her tek hata ve her ikili (basarisizliktan sonraki silme cagrisi dahil). */
  before = after;
  ostest_color(box, 0.75f);
  fk_start();
  ostest_save(box);
  after = fk_live(CONF);
  check(!same(&before, &after), "icerik degisti", 0, 0);
  for (int a = -1; a < calls; a++)
    for (int b = a; b <= calls; b++) save_with(box, a, b, 1);

  /* Gidis-donus: yeni durum dosyadan kurulur ve ayni dosyayi yazar. */
  fk_wipe();
  fk_store(CONF, after.s);
  void *two = ostest_new();
  check(ostest_load(two, 0, NULL) == 0 && fk_logged[0] == 0, "yukleme", 0, 0);
  int reads = fk_calls;
  ostest_save(two);
  fk_text round = fk_live(CONF);
  check(same(&round, &after), "gidis-donus ayni dosya", 0, 0);

  /* Her satirda okuma hatasi: hicbir satir uygulanmaz, cikistaki kayit bastirilir. */
  int failed_reads = 0;
  for (int a = 0; a < reads; a++) {
    fk_wipe();
    fk_store(CONF, after.s);
    fk_fail_a = a;
    int p = ostest_load(two, 0, NULL);
    int gets = fk_kind[a] == FK_GETS;
    failed_reads += gets;
    check(p == (gets ? 1 : 0), "okuma politikasi", a, 0);
    check(gets ? strstr(fk_logged, "read_failed") != NULL : fk_logged[0] == 0, "okuma gunlugu", a, 0);
    check(fk_opened == 0, "okuma: acik tutamac", a, 0);
  }
  check(failed_reads == 28, "27 satir ve dosya sonu", failed_reads, 0);

  /* Ayar dizini bilinmiyor: hicbir dosya cagrisi yok, tipli ret. */
  fk_wipe();
  fk_root = "";
  ostest_load(two, 0, NULL);
  check(strstr(fk_logged, "\"session_load\"") && strstr(fk_logged, "no_session_path"), "yol yok: yukleme", 0, 0);
  fk_start();
  ostest_save(two);
  check(strstr(fk_logged, "\"session_save\"") && strstr(fk_logged, "no_session_path") && fk_calls == 0, "yol yok: kayit", 0, 0);

  ostest_free(two);
  ostest_free(box);
  fprintf(stderr, "os_session: total=%ld fail=%ld\n", total, bad);
  return bad != 0;
}
