/* tests/proofs/os.c: POSIX isletim sistemi arka ucunun saf hesaplari ve yolu (os_posix/os_pure.dats) ve kalicilik
   sirasi (sys/stdio.dats + os_posix/os_files.dats), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include <stdarg.h>
#include <stdio.h>
#include <unistd.h>
#include "os_posix_os_pure_dats.c"

/* nanosleep istegi: butun 2^32 mikrosaniye degeri; EINVAL veren alan (tv_nsec disinda [0, 1e9)) kurulamaz. */
void p_os_sleep(void) {
  uint32_t u = nondet_uint();
  long s = S_usec_to_sec(u), n = S_usec_to_nsec(u);
  MP_CHECK(s == (long)(u / 1000000u) && s >= 0, "tam saniye");
  MP_CHECK(n == (long)(u % 1000000u) * 1000 && n >= 0 && n < 1000000000L, "kalan mikrosaniye, nanosaniye olarak: EINVAL yok, kayip yok");
  MP_END();
}

/* Saat: tv_sec < 2^53 (285 milyon yil) ve POSIX'in tv_nsec araligi. */
void p_os_clock(void) {
  long s = nondet_long(), n = nondet_long();
  __CPROVER_assume(0 <= s && s < 9007199254740992L && 0 <= n && n < 1000000000L);
  double t = S_timespec_seconds(s, n);
  MP_CHECK(t >= (double)s && t <= (double)s + 1.0, "sonlu, saniyesinin icinde; saniye ilerledikce geri gitmez");
  MP_END();
}

/* Ayar dosyasinin yolu: libc'nin iki sozlesmesi modellenir (ISO C99 7.19.6.5 snprintf, POSIX strnlen); sys/text_io.dats,
   sys/libc.dats ve sys/ret.dats uretilen C'dir. */
#define HOME_N 12
#define PATH_N 52
size_t strnlen(const char *s, size_t cap) {
  size_t n = 0;
  while (n < cap && s[n]) n++;
  return n;
}
int snprintf(char *b, size_t cap, const char *fmt, ...) {
  va_list ap;
  MP_CHECK(strcmp(fmt, "%s%s") == 0, "yol bicimi");
  va_start(ap, fmt);
  const char *s = va_arg(ap, const char *);
  size_t n = 0;
  for (int k = 0; k < 2; k++) {
    for (size_t i = 0; s[i]; i++, n++)
      if (n + 1 < cap) b[n] = s[i];
    if (k == 0) s = va_arg(ap, const char *);
  }
  va_end(ap);
  if (cap > 0) b[n < cap ? n : cap - 1] = 0;
  return (int)n;
}
void p_os_path(void) {
  static const char *const SUFFIX[2] = {"/.config/minepaint/session.conf", "/.config/minepaint/session.conf.tmp"};
  char home[HOME_N + 1], buf[PATH_N];
  int cap = nondet_int(), k = nondet_bool();
  home[HOME_N] = 0;
  __CPROVER_assume(1 <= cap && cap <= PATH_N);
  size_t h = strnlen(home, HOME_N), t = strlen(SUFFIX[k]);
  /* tampon tam `cap` baytlik: tasma ispatlayicinin sinir denetimine takilir */
  char *b = buf + (PATH_N - cap);
  const char *suffix = S_config_suffix(TAG(k));
  MP_CHECK(strcmp(suffix, SUFFIX[k]) == 0, "dosyanin yeri");
  _Bool ok = S_config_path(b, cap, home, (char *)suffix);
  MP_CHECK(ok == (h > 0 && h + t < (size_t)cap), "yol ancak HOME doluysa ve NUL'uyla birlikte sigarsa kullanilir");
  if (ok) {
    size_t i = nondet_size_t();
    __CPROVER_assume(i <= h + t);
    MP_CHECK(b[i] == (i < h ? home[i] : SUFFIX[k][i - h]), "yol HOME + dosyanin yeridir, NUL ile biter");
  }
  MP_END();
}

/* Kalicilik sirasi: dort C cagrisi sozlesmesiyle modellenir (on kosulu iddia, sonucu belirlenimsiz). */
static int file_obj, flush_r, sync_r, close_r, flushes, syncs, closes;
int fflush(FILE *f) { MP_CHECK((void *)f == &file_obj && !closes, "acik dosya"); flushes++; return flush_r; }
int fileno(FILE *f) { MP_CHECK((void *)f == &file_obj && !closes, "acik dosya"); return 7; }
int fsync(int d) { MP_CHECK(d == 7 && flushes == 1 && flush_r == 0 && !closes, "once bosaltma, sonra diske indirme, ayni dosya"); syncs++; return sync_r; }
int fclose(FILE *f) { MP_CHECK((void *)f == &file_obj, "ayni dosya"); closes++; return close_r; }
void *file_commit(void *f);
void p_os_commit(void) {
  flush_r = nondet_int(), sync_r = nondet_int(), close_r = nondet_int();
  void *fate = file_commit(&file_obj);
  MP_CHECK(closes == 1, "dosya her yolda tam bir kez kapanir");
  MP_CHECK((fate == TAG(0)) == (flush_r == 0 && sync_r == 0 && close_r == 0) && (fate != TAG(0) || syncs == 1), "CommitOk: uc adim da basarili");
  MP_CHECK((fate == TAG(1)) == (flush_r != 0 || sync_r != 0), "CommitSyncFailed: bosaltma ya da indirme basarisiz");
  MP_END();
}
