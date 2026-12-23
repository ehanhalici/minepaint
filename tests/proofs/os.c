/* tests/proofs/os.c: POSIX isletim sistemi arka ucunun saf hesaplari (os_posix/os_pure.dats), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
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
