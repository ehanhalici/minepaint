/* tests/fault/fault_shim.c
 * LD_PRELOAD hata enjeksiyonu: oturum dosyasina (session.conf / session.conf.tmp) ait libc cagrilarinin
 * secilen N. cagrisini basarisiz kilar. Kaynak degisikligi gerektirmez; scripts/fault_tests.sh clang ile
 * derler ve GERCEK minepaint ikilisine LD_PRELOAD ile verir.
 *
 * Eslesme (Mesa/X kutuphanelerine dokunmamak icin): yalniz yolu MP_FAULT_MATCH alt dizesini iceren (varsayilan
 * "/.config/minepaint/session.conf") fopen akislari izlenir; fputs/fwrite/fflush/fclose/fgets yalniz izlenen
 * FILE* icin, fsync yalniz izlenen akisin fd'si icin, rename/unlink yalniz yol eslesirse, mkdir yalniz yol
 * MP_FAULT_MKDIR_SUFFIX ile biterse (varsayilan "/.config/minepaint") sayilir. Digerleri dogrudan libc'ye gider.
 *
 * Ortam:
 *   MP_FAULT="op[:n],op[:n],..."   op: fputs fwrite fflush fsync fclose rename mkdir fgets unlink.
 *                                  n: eslesen kacinci cagri basarisiz olur (varsayilan 1; 0 = hepsi).
 *   MP_FAULT_MATCH=<alt dize>      izlenen dosya yolu alt dizesi (ornek: "session.conf.tmp" yalniz gecici dosya).
 *   MP_FAULT_LOG=<dosya>           her eslesen cagri `call <op> <k> <yol>`, her enjeksiyon `inject <op> <k> <yol>`
 *                                  satiri (ham write(2) ile; stdio'ya girmez).
 * Basarisizlik bicimi: fputs EOF/ENOSPC (yazmaz), fwrite 0/ENOSPC, fflush EOF/EIO (bosaltmaz), fsync -1/EIO,
 * fclose akisi GERCEKTEN kapatir sonra EOF/EIO, rename -1/EACCES (tasimaz), mkdir -1/EACCES (olusturmaz),
 * fgets NULL/EIO (okumaz) ve akisin hata gostergesini kurar: ayni akista ferror(3) bundan sonra 1 doner (glibc'nin
 * _IO_ERR_SEEN bayragina dokunulmaz; ferror izlenen akis icin burada yanitlanir), unlink -1/EACCES (silmez).
 * Sinir: fclose sonrasi ayni FILE* adresi yeni bir akisa verilirse hata gostergesi kapanista temizlenir.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

enum { OP_FPUTS, OP_FWRITE, OP_FFLUSH, OP_FSYNC, OP_FCLOSE, OP_RENAME, OP_MKDIR, OP_FGETS, OP_UNLINK, OP_N };
static const char *const op_names[OP_N] = {
  "fputs", "fwrite", "fflush", "fsync", "fclose", "rename", "mkdir", "fgets", "unlink"
};

static int g_ready;
static int g_fail_at[OP_N];  /* -1: enjeksiyon yok; 0: hepsi; k: k. cagri */
static int g_calls[OP_N];
static char g_match[512] = "/.config/minepaint/session.conf";
static char g_mkdir_suffix[256] = "/.config/minepaint";
static char g_log[1024];
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;

#define MAXTRACK 16
static struct { FILE *f; int fd; int err; char path[512]; } g_track[MAXTRACK];

static void init(void) {
  const char *s;
  int i;
  if (g_ready) return;
  for (i = 0; i < OP_N; i++) g_fail_at[i] = -1;
  if ((s = getenv("MP_FAULT_MATCH")) && *s) snprintf(g_match, sizeof g_match, "%s", s);
  if ((s = getenv("MP_FAULT_MKDIR_SUFFIX")) && *s) snprintf(g_mkdir_suffix, sizeof g_mkdir_suffix, "%s", s);
  if ((s = getenv("MP_FAULT_LOG")) && *s) snprintf(g_log, sizeof g_log, "%s", s);
  if ((s = getenv("MP_FAULT")) && *s) {
    char buf[512], *tok, *save = NULL;
    snprintf(buf, sizeof buf, "%s", s);
    for (tok = strtok_r(buf, ",", &save); tok; tok = strtok_r(NULL, ",", &save)) {
      char *colon = strchr(tok, ':');
      int n = 1;
      if (colon) { *colon = 0; n = atoi(colon + 1); }
      for (i = 0; i < OP_N; i++)
        if (strcmp(tok, op_names[i]) == 0) g_fail_at[i] = n;
    }
  }
  g_ready = 1;
}

static void logline(const char *kind, int op, int k, const char *path) {
  char line[700];
  int fd, n;
  if (!g_log[0]) return;
  n = snprintf(line, sizeof line, "%s %s %d %s\n", kind, op_names[op], k, path ? path : "-");
  fd = open(g_log, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0644);
  if (fd < 0) return;
  if (write(fd, line, (size_t)n) < 0) { /* gunluk en iyi caba */ }
  close(fd);
}

/* Eslesen cagriyi sayar; bu cagri basarisiz olacaksa 1. Kilit cagiran tarafindan tutulur. */
static int hit(int op, const char *path) {
  int k = ++g_calls[op];
  int fail = g_fail_at[op] == 0 || g_fail_at[op] == k;
  logline("call", op, k, path);
  if (fail) logline("inject", op, k, path);
  return fail;
}

static int track_find_f(FILE *f) {
  int i;
  for (i = 0; i < MAXTRACK; i++) if (f && g_track[i].f == f) return i;
  return -1;
}

static int track_find_fd(int fd) {
  int i;
  for (i = 0; i < MAXTRACK; i++) if (g_track[i].f && g_track[i].fd == fd) return i;
  return -1;
}

#define REAL(ret, name, args) \
  static ret(*real_##name) args; \
  if (!real_##name) real_##name = (ret(*) args)dlsym(RTLD_NEXT, #name)

static FILE *track_open(FILE *f, const char *path) {
  int i;
  if (!f || !path || !strstr(path, g_match)) return f;
  pthread_mutex_lock(&g_mu);
  for (i = 0; i < MAXTRACK; i++) {
    if (!g_track[i].f) {
      g_track[i].f = f;
      g_track[i].fd = fileno(f);
      g_track[i].err = 0;
      snprintf(g_track[i].path, sizeof g_track[i].path, "%s", path);
      break;
    }
  }
  pthread_mutex_unlock(&g_mu);
  return f;
}

FILE *fopen(const char *path, const char *mode) {
  REAL(FILE *, fopen, (const char *, const char *));
  init();
  return track_open(real_fopen(path, mode), path);
}

FILE *fopen64(const char *path, const char *mode) {
  REAL(FILE *, fopen64, (const char *, const char *));
  init();
  return track_open(real_fopen64(path, mode), path);
}

/* Izlenen akista op'u sayar; basarisiz olacaksa 1 (ve yolu `path_out`a kopyalar). */
static int stream_hit(int op, FILE *f) {
  int i, fail = 0;
  init();
  pthread_mutex_lock(&g_mu);
  i = track_find_f(f);
  if (i >= 0) fail = hit(op, g_track[i].path);
  pthread_mutex_unlock(&g_mu);
  return fail;
}

int fputs(const char *s, FILE *f) {
  REAL(int, fputs, (const char *, FILE *));
  if (stream_hit(OP_FPUTS, f)) { errno = ENOSPC; return EOF; }
  return real_fputs(s, f);
}

size_t fwrite(const void *p, size_t sz, size_t n, FILE *f) {
  REAL(size_t, fwrite, (const void *, size_t, size_t, FILE *));
  if (stream_hit(OP_FWRITE, f)) { errno = ENOSPC; return 0; }
  return real_fwrite(p, sz, n, f);
}

int fflush(FILE *f) {
  REAL(int, fflush, (FILE *));
  if (f && stream_hit(OP_FFLUSH, f)) { errno = EIO; return EOF; }
  return real_fflush(f);
}

/* Enjekte edilen okuma hatasi akisin hata gostergesini kurar (gercek EIO'daki gibi ferror != 0). */
static void stream_set_err(FILE *f) {
  int i;
  pthread_mutex_lock(&g_mu);
  i = track_find_f(f);
  if (i >= 0) g_track[i].err = 1;
  pthread_mutex_unlock(&g_mu);
}

char *fgets(char *b, int n, FILE *f) {
  REAL(char *, fgets, (char *, int, FILE *));
  if (stream_hit(OP_FGETS, f)) { stream_set_err(f); errno = EIO; return NULL; }
  return real_fgets(b, n, f);
}

int ferror(FILE *f) {
  REAL(int, ferror, (FILE *));
  int i, err = 0;
  init();
  pthread_mutex_lock(&g_mu);
  i = track_find_f(f);
  if (i >= 0) err = g_track[i].err;
  pthread_mutex_unlock(&g_mu);
  return err ? 1 : real_ferror(f);
}

int fclose(FILE *f) {
  REAL(int, fclose, (FILE *));
  int i, fail = 0, r;
  init();
  pthread_mutex_lock(&g_mu);
  i = track_find_f(f);
  if (i >= 0) {
    fail = hit(OP_FCLOSE, g_track[i].path);
    g_track[i].f = NULL;
    g_track[i].err = 0;
  }
  pthread_mutex_unlock(&g_mu);
  r = real_fclose(f);
  if (fail) { errno = EIO; return EOF; }
  return r;
}

int fsync(int fd) {
  REAL(int, fsync, (int));
  int i, fail = 0;
  init();
  pthread_mutex_lock(&g_mu);
  i = track_find_fd(fd);
  if (i >= 0) fail = hit(OP_FSYNC, g_track[i].path);
  pthread_mutex_unlock(&g_mu);
  if (fail) { errno = EIO; return -1; }
  return real_fsync(fd);
}

static int path_hit(int op, const char *a, const char *b) {
  int fail = 0;
  init();
  pthread_mutex_lock(&g_mu);
  if ((a && strstr(a, g_match)) || (b && strstr(b, g_match))) fail = hit(op, a);
  pthread_mutex_unlock(&g_mu);
  return fail;
}

int rename(const char *a, const char *b) {
  REAL(int, rename, (const char *, const char *));
  if (path_hit(OP_RENAME, a, b)) { errno = EACCES; return -1; }
  return real_rename(a, b);
}

int unlink(const char *p) {
  REAL(int, unlink, (const char *));
  if (path_hit(OP_UNLINK, p, NULL)) { errno = EACCES; return -1; }
  return real_unlink(p);
}

int mkdir(const char *p, mode_t m) {
  REAL(int, mkdir, (const char *, mode_t));
  int fail = 0;
  size_t lp, ls;
  init();
  lp = strlen(p);
  ls = strlen(g_mkdir_suffix);
  pthread_mutex_lock(&g_mu);
  if (lp >= ls && strcmp(p + lp - ls, g_mkdir_suffix) == 0) fail = hit(OP_MKDIR, p);
  pthread_mutex_unlock(&g_mu);
  if (fail) { errno = EACCES; return -1; }
  return real_mkdir(p, m);
}
