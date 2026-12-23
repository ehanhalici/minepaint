/* tests/os/fake/fake_fs.c: bellekte dosya sistemi, elle ilerleyen saat ve gunluk (YALNIZ test).
 * Her dosyanin iki icerigi vardir: canli (yazilan) ve kalici (son esitlemede diske inen). Yer degistirme dizinde atomik ve
 * kalicidir ama dosyanin KALICI icerigini tasir: esitlenmeden yerine konan dosya guc kesintisinde bos cikar. */
#include "fake_fs.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define FILES 4
typedef struct { int used, live_n, disk_n; char name[256], live[FK_CAP], disk[FK_CAP]; } inode;
typedef struct { inode *i; int at, write, err; } handle;

const char *fk_root = "C:\\Users\\x\\AppData\\Roaming";
int fk_calls, fk_kind[1024], fk_fail_a = -1, fk_fail_b = -1, fk_capacity = FK_CAP, fk_opened;
void (*fk_after)(void);
char fk_logged[4096];
static inode fs[FILES];
static int dir_made;
static double now;

static inode *find(const char *p) {
  for (int k = 0; k < FILES; k++)
    if (fs[k].used && strcmp(fs[k].name, p) == 0) return &fs[k];
  return NULL;
}
static inode *make(const char *p) {
  for (int k = 0; k < FILES; k++)
    if (!fs[k].used) {
      memset(&fs[k], 0, sizeof fs[k]);
      fs[k].used = 1;
      snprintf(fs[k].name, sizeof fs[k].name, "%s", p);
      return &fs[k];
    }
  abort();
}
/* Cagriyi kaydeder; 1 = bu cagri basarisiz olacak. */
static int fails(int kind) {
  int n = fk_calls++;
  if (n < 1024) fk_kind[n] = kind;
  return n == fk_fail_a || n == fk_fail_b;
}
static int done(int r) {
  if (fk_after) fk_after();
  return r;
}

void fk_start(void) { fk_calls = 0; fk_fail_a = fk_fail_b = -1; fk_logged[0] = 0; }
void fk_wipe(void) { memset(fs, 0, sizeof fs); dir_made = 0; fk_start(); }
void fk_store(const char *p, const char *s) {
  inode *i = find(p);
  if (!i) i = make(p);
  i->live_n = i->disk_n = (int)strlen(s);
  memcpy(i->live, s, strlen(s)), memcpy(i->disk, s, strlen(s));
  dir_made = 1;
}
static fk_text text_of(const char *p, int disk) {
  fk_text t = {0};
  inode *i = find(p);
  if (!i) return t;
  t.there = 1, t.len = disk ? i->disk_n : i->live_n;
  memcpy(t.s, disk ? i->disk : i->live, (size_t)t.len);
  return t;
}
fk_text fk_live(const char *p) { return text_of(p, 0); }
fk_text fk_durable(const char *p) { return text_of(p, 1); }

/* --- Yuz (fake.sats) --- */
int fk_ticks(double *t) { *t = now; return 1; }
int fk_sleep(unsigned usec) { now += usec / 1e6; return 1; }
void fk_log(const char *m) {
  size_t n = strlen(fk_logged);
  snprintf(fk_logged + n, sizeof fk_logged - n, "%s\n", m);
  if (getenv("FAKE_LOG_STDERR")) fprintf(stderr, "%s\n", m);
}
const char *fk_config_root(void) { return fk_root; }
int fk_root_known(void) { return fk_root[0] != 0; }
int fk_mkdir(const char *p) {
  (void)p;
  int bad = fails(FK_MKDIR) || dir_made;
  if (!bad) dir_made = 1;
  return done(!bad);
}
void *fk_open(const char *p, int write) {
  int bad = fails(write ? FK_OPEN_W : FK_OPEN_R);
  inode *i = find(p);
  if (bad || (!write && !i) || (write && !dir_made)) { done(0); return NULL; }
  if (!i) i = make(p);
  if (write) i->live_n = i->disk_n = 0;
  handle *h = calloc(1, sizeof *h);
  h->i = i, h->write = write;
  fk_opened++;
  done(1);
  return h;
}
int fk_is_open(void *f) { return f != NULL; }
void fk_drop_null(void *f) { (void)f; }
int fk_put(void *f, const char *s) {
  handle *h = f;
  int n = (int)strlen(s), bad = fails(FK_PUT);
  if (!h->write || h->i->live_n + n > FK_CAP) abort();
  if (!bad) memcpy(h->i->live + h->i->live_n, s, (size_t)n), h->i->live_n += n;
  return done(!bad);
}
int fk_gets(void *f, char *b, int cap) {
  handle *h = f;
  int n = 0;
  if (h->write) abort();
  if (fails(FK_GETS)) { h->err = 1; return done(0); }
  while (n < cap - 1 && h->at < h->i->live_n) {
    b[n++] = h->i->live[h->at++];
    if (b[n - 1] == '\n') break;
  }
  b[n] = 0;
  return done(n > 0);
}
int fk_error(void *f) { return ((handle *)f)->err; }
int fk_sync(void *f) {
  handle *h = f;
  int bad = fails(FK_SYNC) || h->i->live_n > fk_capacity;
  if (!bad) memcpy(h->i->disk, h->i->live, (size_t)h->i->live_n), h->i->disk_n = h->i->live_n;
  return done(!bad);
}
int fk_close(void *f) {
  int bad = fails(FK_CLOSE);
  free(f);
  fk_opened--;
  return done(!bad);
}
int fk_remove(const char *p) {
  inode *i = find(p);
  int bad = fails(FK_REMOVE) || !i;
  if (!bad) i->used = 0;
  return done(!bad);
}
int fk_replace(const char *tmp, const char *dst) {
  inode *a = find(tmp), *b = find(dst);
  int bad = fails(FK_REPLACE) || !a;
  if (!bad) {
    if (b) b->used = 0;
    snprintf(a->name, sizeof a->name, "%s", dst);
  }
  return done(!bad);
}
