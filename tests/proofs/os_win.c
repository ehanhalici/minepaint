/* tests/proofs/os_win.c: Windows isletim sistemi arka ucu (src/os_win), patsopt'un URETTIGI C uzerinde. Windows basligi yoktur:
 * cagrilan her Win32/CRT islevi burada SOZLESMESIYLE modellenir (on kosulu iddia, sonucu belirlenimsiz). Modeller belgedeki
 * davranistan fazlasini vermez; gercek islevle uyumlari wine'da sinanir (tests/os/run_win.sh).
 * Uretilen birimlerin kayit tipleri ayni adi tasidigindan kosum basina bir birim alinir: -D W_PURE | W_CLOCK | W_FILES | W_LOG. */
#include "proof.h"
#include <stdio.h>

typedef union { struct { uint32_t LowPart, HighPart; } u; uint64_t QuadPart; } ULARGE_INTEGER;
typedef union { struct { uint32_t LowPart; int32_t HighPart; } u; long long QuadPart; } LARGE_INTEGER;
#define MAX_PATH 260
#define CP_UTF8 65001u
#define MOVEFILE_REPLACE_EXISTING 1u
#define MOVEFILE_WRITE_THROUGH 8u
#define STD_ERROR_HANDLE 4294967284u
#define SYNCHRONIZE 0x100000u
#define TIMER_MODIFY_STATE 2u
#define CREATE_WAITABLE_TIMER_HIGH_RESOLUTION 2u
#define INFINITE 4294967295u
typedef uint16_t w16;
unsigned short nondet_ushort(void);
char nondet_char(void);

/* --- Dis islevler (tanimlari asagida) --- */
int QueryPerformanceCounter(void *t);
int QueryPerformanceFrequency(void *f);
void *CreateWaitableTimerExW(void *sec, void *name, uint32_t flags, uint32_t access);
int SetWaitableTimer(void *t, void *due, int period, void *cb, void *arg, int resume);
uint32_t WaitForSingleObject(void *h, uint32_t ms);
int CloseHandle(void *h);
void Sleep(uint32_t ms);
void *GetStdHandle(uint32_t id);
uint32_t GetFileType(void *h);
int WriteFile(void *h, const void *s, uint32_t n, void *written, void *ov);
void OutputDebugStringA(const char *s);
int MultiByteToWideChar(uint32_t cp, uint32_t flags, const char *s, int cb, void *dst, int cch);
uint32_t GetEnvironmentVariableW(void *name, void *dst, uint32_t n);
void *_wfopen(void *path, void *mode);
int _fileno(void *f);
int _commit(int d);
int CreateDirectoryW(void *path, void *sec);
int DeleteFileW(void *path);
int MoveFileExW(void *a, void *b, uint32_t flags);

#ifdef W_PURE
#include "os_win_os_win_pure_dats.c"

/* --- Uyku hesabi: butun 2^32 girdi --- */
void p_win_sleep_units(void) {
  uint32_t u = nondet_uint();
  long long d = S_wait_due(u), want = 10LL * u;
  uint32_t m = S_wait_ms(u);
  MP_CHECK(d == -20LL * (((long long)u + 1) / 2), "vade: -20 * tavan(us / 2) adim (100 ns)");
  MP_CHECK(-d >= want && -d <= want + 10, "en az istenen sure, en cok 1 us fazlasi");
  MP_CHECK(1000ULL * m >= 16000ULL + u && 1000ULL * m <= 17000ULL + u && m != INFINITE, "Sleep: en az 16 ms pay, INFINITE degil");
  MP_END();
}

/* --- Saat: butun 2^64 sayac ve siklik cifti --- */
typedef __typeof__(S_ticks_seconds(0, 0)) time_read;
void p_win_clock_accept(void) {
  size_t t = nondet_size_t(), f = nondet_size_t();
  _Bool big = f == 0 || f > 2147483647u;
  time_read r = S_ticks_seconds(t, f);
  MP_CHECK(!(big && r.atslab__0), "sifir ya da 2^31 - 1'i asan siklik reddedilir");
  MP_CHECK(r.atslab__0 || r.atslab__1 == 0.0, "ret: zaman 0");
  MP_CHECK(!(t >> 63) || !r.atslab__0, "negatif sayac reddedilir");
  MP_END();
}
#endif

/* Saatin degeri uc adimda: (1) t = sec * f + rem, rem < f: tamsayi bolme ve kalan tanimlariyla verilir (bolumun tekligi);
 * (2) rem / f bolumu [0, 1] icindedir (p_win_clock_div: gercek dbl_range_div, her siklik); (3) toplama (burasi: bolum
 * yerine (2)'yi saglayan HER double). Boylece ispat butun siklik ve sayaclari kapsar, cozucuye 64 bit bolme dusmez.
 * ISPAT DISI: rem buyurken bolumun azalmamasi IEEE 754'un dogru yuvarlamasina dayanir (cozucu 590 sn'de bitiremedi);
 * Windows'un 10 MHz'i icin 10^7 kalanin hepsi calistirilarak denenir (tests/os/ticks.dats, run_win.sh). */
#ifdef W_SPLIT
#include "pats_ccomp_config.h"
#include "pats_ccomp_basics.h"
#include "pats_ccomp_typedefs.h"
#include "prelude/CATS/integer_size.cats"
size_t mp_div(size_t t, size_t f);
size_t mp_mod(size_t t, size_t f);
#undef atspre_g1uint_div_size
#undef atspre_g1uint_mod_size
#define atspre_g1uint_div_size mp_div
#define atspre_g1uint_mod_size mp_mod
#include "os_win_os_win_pure_dats.c"
static size_t g_t, g_f, g_sec, g_rem;
static double g_q;
size_t mp_div(size_t t, size_t f) { MP_CHECK(t == g_t && f == g_f, "bolum: sayac / siklik"); return g_sec; }
size_t mp_mod(size_t t, size_t f) { MP_CHECK(t == g_t && f == g_f, "kalan: sayac % siklik"); return g_rem; }
typedef __typeof__(S_dbl_range_div(0.0, 0.0)) range_dbl;
range_dbl S_dbl_range_div(double num, double range) {
  MP_CHECK(num == (double)g_rem && range == (double)g_f, "kesir: kalan / siklik, ikisi de kesin");
  range_dbl r = {TAG(1), g_q};
  return r;
}
typedef __typeof__(S_ticks_seconds(0, 0)) time_read;
static time_read at(size_t sec, double q) {
  g_t = nondet_size_t(), g_f = nondet_uint(), g_sec = sec, g_rem = nondet_uint(), g_q = q;
  __CPROVER_assume(1 <= g_f && g_f <= 2147483647u && g_rem < g_f && 0.0 <= q && q <= 1.0);
  return S_ticks_seconds(g_t, g_f);
}
void p_win_clock_value(void) {
  size_t sec = nondet_size_t();
  double q = nondet_double();
  time_read r = at(sec, q);
  double t = r.atslab__1;
  MP_CHECK(r.atslab__0 == (sec <= 2147483647u), "kabul: tam 2^31 saniyeye kadar; daha buyugu ret");
  if (r.atslab__0) {
    double s = (double)sec, e = (t - s) - q;
    MP_CHECK(t >= s && t <= s + 1.0, "sonlu, saniyesinin icinde; saniye ilerledikce geri gitmez");
    MP_CHECK(e >= -0x1p-23 && e <= 0x1p-23, "toplamanin yuvarlamasi en cok 2^-23 sn");
  }
  MP_END();
}
void p_win_clock_mono(void) {
  size_t sec = nondet_uint();
  double a = nondet_double(), b = nondet_double();
  __CPROVER_assume(sec <= 2147483647u && a <= b);
  time_read x = at(sec, a), y = at(sec, b);
  MP_CHECK(x.atslab__0 && y.atslab__0 && x.atslab__1 <= y.atslab__1, "ayni saniyede kesir azalmazsa zaman azalmaz");
  MP_END();
}
#endif

/* Adim (2): gercek bolme. */
#ifdef W_DIV
#include "sys_nzfloat_dats.c"
#define DIV_T __typeof__(S_dbl_range_div(0.0, 0.0))
void p_win_clock_div(void) {
  uint32_t f = nondet_uint(), a = nondet_uint();
  __CPROVER_assume(1 <= f && f <= 2147483647u && a < f);
  DIV_T x = S_dbl_range_div((double)a, (double)f);
  MP_CHECK(x.atslab__1 >= 0.0 && x.atslab__1 <= 1.0, "kesir [0, 1] icinde");
  MP_END();
}
#endif

#ifdef W_CLOCK
#include "os_win_os_clock_dats.c"
/* --- Uyku kabugu --- */
static int timer_obj, t_open, t_due, t_waited, slept_ms_calls;
static long long due_set;
static uint32_t slept_ms;
int QueryPerformanceCounter(void *t) { ((ULARGE_INTEGER *)t)->QuadPart = nondet_size_t(); return nondet_int(); }
int QueryPerformanceFrequency(void *f) { ((ULARGE_INTEGER *)f)->QuadPart = nondet_size_t(); return nondet_int(); }
void *CreateWaitableTimerExW(void *sec, void *name, uint32_t flags, uint32_t access) {
  MP_CHECK(!sec && !name && flags == CREATE_WAITABLE_TIMER_HIGH_RESOLUTION && access == (SYNCHRONIZE | TIMER_MODIFY_STATE), "zamanlayici argumanlari");
  if (nondet_bool()) return NULL;
  t_open++;
  return &timer_obj;
}
int SetWaitableTimer(void *t, void *due, int period, void *cb, void *arg, int resume) {
  MP_CHECK(t == &timer_obj && t_open == 1 && period == 0 && !cb && !arg && !resume, "acik zamanlayiciya tek seferlik vade");
  int r = nondet_int();
  if (r) t_due = 1, due_set = ((LARGE_INTEGER *)due)->QuadPart;
  return r;
}
uint32_t WaitForSingleObject(void *h, uint32_t ms) {
  MP_CHECK(h == &timer_obj && t_open == 1 && t_due == 1 && ms == INFINITE, "yalniz kurulmus vade beklenir");
  uint32_t r = nondet_uint();
  t_due = 0;
  if (r == 0) t_waited = 1;
  return r;
}
int CloseHandle(void *h) { MP_CHECK(h == &timer_obj && t_open == 1, "acik tutamac kapatilir"); t_open--; return nondet_int(); }
void Sleep(uint32_t ms) { slept_ms_calls++, slept_ms = ms; }
void p_win_sleep(void) {
  uint32_t u = nondet_uint();
  void *fate = sleep_usec(u);
  MP_CHECK(t_open == 0 && t_due == 0, "zamanlayici her yolda tam bir kez kapatilir, kurulu vade kalmaz");
  MP_CHECK((t_waited && -due_set >= 10LL * u) || (slept_ms_calls == 1 && 1000ULL * slept_ms >= 16000ULL + u), "her hata birlesiminde en az istenen sure beklenir");
  MP_CHECK(slept_ms_calls <= 1 && fate == TAG(0), "en cok bir yedek uyku; sonuc SleepFull");
  MP_END();
}

#endif

#ifdef W_FILES
#include "os_win_os_files_dats.c"
/* --- Yol --- */
static const char *const SUFFIX[3] = {"\\MinePaint\\session.conf", "\\MinePaint\\session.conf.tmp", "\\MinePaint"};
static uint32_t env_ret;     /* GetEnvironmentVariableW donusu: her deger */
static uint32_t gi;          /* secilmis (belirlenimsiz) konum: her konum icin ayni ispat */
static w16 gv;               /* APPDATA'nin o konumdaki birimi */
static _Bool widen_failed;
static int used;             /* yolu alan cagri sayisi */
static int is_w(const w16 *w, const char *s) {
  size_t i = 0;
  for (; s[i]; i++) if (w[i] != (w16)s[i]) return 0;
  return w[i] == 0;
}
uint32_t GetEnvironmentVariableW(void *name, void *dst, uint32_t n) {
  w16 *d = dst;
  MP_CHECK(is_w(name, "APPDATA"), "ortam degiskeninin adi");
  MP_CHECK(n > 0 && __CPROVER_w_ok(d, 2 * (size_t)n), "nSize tamponu asmaz");
  if (n > 0 && nondet_bool()) d[nondet_uint() % n] = nondet_ushort();   /* basarisizlikta icerik belirsiz */
  if (0 < env_ret && env_ret < n) {
    if (gi < env_ret) d[gi] = gv;
    d[env_ret] = 0;
  }
  return env_ret;
}
int MultiByteToWideChar(uint32_t cp, uint32_t flags, const char *s, int cb, void *dst, int cch) {
  w16 *d = dst;
  MP_CHECK(cp == CP_UTF8 && flags == 0 && cb == -1, "NUL'a kadar UTF-8");
  MP_CHECK(cch > 0 && __CPROVER_w_ok(d, 2 * (size_t)cch), "cch tamponu asmaz ve sifir degildir (sifir yalniz boy sorar)");
  int n = 0;
  _Bool fail = nondet_bool();
  for (; s[n]; n++) {
    MP_CHECK((unsigned char)s[n] < 128, "metin ASCII: bir bayt bir birimdir");
    if (n < cch) d[n] = (w16)s[n];
  }
  if (fail || n + 1 > cch) { widen_failed |= fail; return 0; }
  d[n] = 0;
  return n + 1;
}
/* path = APPDATA + SUFFIX[k], NUL'uyla. */
static void whole_path(const w16 *p, int k) {
  used++;
  MP_CHECK(gi >= env_ret || p[gi] == gv, "yol APPDATA ile baslar (her konum)");
  MP_CHECK(is_w(p + env_ret, SUFFIX[k]), "ardindan dosyanin yeri ve sonlandirici");
}
static int want_file, want_write;
static int file_obj;
static _Bool opened;
void *_wfopen(void *path, void *mode) {
  whole_path(path, want_file);
  MP_CHECK(is_w(mode, want_write ? "wb" : "rb"), "ikili kip");
  opened = nondet_bool();
  return opened ? &file_obj : NULL;
}
static int sys_ret;
int CreateDirectoryW(void *path, void *sec) { whole_path(path, 2); MP_CHECK(!sec, "varsayilan haklar"); return sys_ret; }
int DeleteFileW(void *path) { whole_path(path, 1); return sys_ret; }
int MoveFileExW(void *a, void *b, uint32_t flags) {
  whole_path(a, 1), whole_path(b, 0);
  MP_CHECK(flags == (MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH), "var olanin uzerine, diske inerek");
  return sys_ret;
}
static void env_any(void) { env_ret = nondet_uint(), gi = nondet_uint(), gv = nondet_ushort(), sys_ret = nondet_int(); }
static _Bool fits(int k, int cap) {
  size_t lim = cap < MAX_PATH ? (size_t)cap : MAX_PATH;
  return env_ret > 0 && (size_t)env_ret + strlen(SUFFIX[k]) + 1 <= lim;
}
void p_win_open(void) {
  int cap = nondet_int();
  char text;
  void *f = NULL;
  env_any();
  want_file = nondet_bool(), want_write = nondet_bool();
  __CPROVER_assume(cap >= 1);
  void *fate = config_open(&text, cap, TAG(want_file), TAG(want_write), &f);
  MP_CHECK(used == (fits(want_file, cap) && !widen_failed), "dosyaya ancak yol tam kurulduysa dokunulur");
  MP_CHECK(widen_failed || (fate == TAG(1)) == !fits(want_file, cap), "OpenNoPath: APPDATA yok ya da yol sigmiyor");
  MP_CHECK((fate == TAG(0)) == (used == 1 && opened) && (fate != TAG(0) || f == &file_obj), "OpenOk: tutamac cagiranindir");
  MP_END();
}
void p_win_dir_remove(void) {
  int cap = nondet_int(), k = nondet_bool() ? 1 : 2;
  char text;
  env_any();
  __CPROVER_assume(cap >= 1);
  _Bool r = k == 2 ? config_dirs(&text, cap) : config_remove(&text, cap, TAG(1));
  MP_CHECK(used == (fits(k, cap) && !widen_failed), "cagri ancak yol tam kurulduysa yapilir");
  MP_CHECK(r == (used == 1 && sys_ret != 0), "sonuc islevin BOOL'udur");
  MP_END();
}
void p_win_replace(void) {
  int c1 = nondet_int(), c2 = nondet_int();
  char t1, t2;
  env_any();
  __CPROVER_assume(c1 >= 1 && c2 >= 1);
  _Bool r = config_replace(&t1, c1, &t2, c2);
  MP_CHECK(used == (fits(1, c1) && fits(0, c2) && !widen_failed ? 2 : 0), "tasima ancak iki yol da kurulduysa; gecici -> oturum");
  MP_CHECK(r == (used == 2 && sys_ret != 0), "sonuc islevin BOOL'udur");
  MP_END();
}

/* --- Kalicilik sirasi --- */
static int flush_r, commit_r, close_r, flushes, commits, closes;
int fflush(FILE *f) { MP_CHECK((void *)f == &file_obj && !closes, "acik dosya"); flushes++; return flush_r; }
int _fileno(void *f) { MP_CHECK(f == &file_obj && !closes, "acik dosya"); return 7; }
int _commit(int d) { MP_CHECK(d == 7 && flushes == 1 && flush_r == 0 && !closes, "once bosaltma, sonra diske indirme, ayni dosya"); commits++; return commit_r; }
int fclose(FILE *f) { MP_CHECK((void *)f == &file_obj, "ayni dosya"); closes++; return close_r; }
void *file_commit(void *f);   /* sys/stdio.dats: iki arka ucun ortak zinciri; diske indirme os_win/os_files.dats */
void p_win_commit(void) {
  flush_r = nondet_int(), commit_r = nondet_int(), close_r = nondet_int();
  void *fate = file_commit(&file_obj);
  MP_CHECK(closes == 1, "dosya her yolda tam bir kez kapanir");
  MP_CHECK((fate == TAG(0)) == (flush_r == 0 && commit_r == 0 && close_r == 0) && (fate != TAG(0) || commits == 1), "CommitOk: uc adim da basarili");
  MP_CHECK((fate == TAG(1)) == (flush_r != 0 || commit_r != 0), "CommitSyncFailed: bosaltma ya da indirme basarisiz");
  MP_END();
}

#endif

#ifdef W_LOG
#include "os_win_os_log_dats.c"
/* --- Gunluk: WriteFile her cagrida istenenin herhangi bir kadarini yazabilir ya da basarisiz olabilir --- */
#define MSG_N 6
static char msg[MSG_N + 1], out[MSG_N + 2];
static uint32_t out_n;
static int std_obj, debug_calls;
static _Bool broken;
static uint32_t file_type;
void *GetStdHandle(uint32_t id) { MP_CHECK(id == STD_ERROR_HANDLE, "stderr"); return &std_obj; }
uint32_t GetFileType(void *h) { MP_CHECK(h == &std_obj, "stderr"); return file_type; }
int WriteFile(void *h, const void *s, uint32_t n, void *written, void *ov) {
  MP_CHECK(h == &std_obj && file_type != 0 && !ov && !broken, "yalniz gecerli tutamaca; basarisizliktan sonra yeniden yazilmaz");
  MP_CHECK(n > 0 && __CPROVER_r_ok(s, n) && out_n + n <= MSG_N + 1, "metnin icinden, satirdan cok degil");
  int r = nondet_int();
  uint32_t w = nondet_uint();
  __CPROVER_assume(w <= n);
  for (uint32_t i = 0; i < w && i < MSG_N + 1; i++) out[out_n + i] = ((const char *)s)[i];
  out_n += w;
  *(uint32_t *)written = w;
  if (r == 0 || w == 0) broken = 1;
  return r;
}
void OutputDebugStringA(const char *s) {
  MP_CHECK(debug_calls == 0 ? s == msg : s[0] == '\n' && s[1] == 0, "ayiklayiciya butun satir");
  debug_calls++;
}
size_t strlen(const char *s) { size_t n = 0; while (s[n]) n++; return n; }
void p_win_log(void) {
  for (int i = 0; i < MSG_N; i++) msg[i] = nondet_char();
  size_t n = strlen(msg);
  file_type = nondet_uint();
  log_error(msg);
  if (file_type != 0 && !broken) {
    size_t i = nondet_size_t();
    __CPROVER_assume(i <= n);
    MP_CHECK(out_n == n + 1 && out[i] == (i < n ? msg[i] : '\n') && debug_calls == 0, "satir ve \\n sirayla, tam bir kez (kismi yazmalar dahil)");
  } else {
    MP_CHECK(debug_calls == 2, "yazilamayan satir hata ayiklayiciya gider");
  }
  MP_END();
}
#endif
