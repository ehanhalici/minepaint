/* T010/T011/T012 fikstur: is parcacigi/surec olusturma, sinyal isleyicisi kurma, kayan nokta ortamini degistirme.
   Beklenen: T010 pthread_create ve fork, T011 signal ve sigaction, T012 fesetround ve _mm_setcsr (oz-sinama:
   scripts/check_tailcall.py). */
#include <fenv.h>
#include <pthread.h>
#include <signal.h>
#include <xmmintrin.h>
static void *rt_body(void *p) { return p; }
int rt_spawn(void) { pthread_t t; return pthread_create(&t, 0, rt_body, 0); }
int rt_fork(void) { return (int)fork(); }
static void rt_handler(int s) { (void)s; }
int rt_sig(void) { return signal(SIGINT, rt_handler) == SIG_ERR; }
int rt_sigact(void) { struct sigaction sa; memset(&sa, 0, sizeof sa); return sigaction(SIGTERM, &sa, 0); }
int rt_round(void) { return fesetround(FE_TOWARDZERO); }
void rt_ftz(void) { _mm_setcsr(_mm_getcsr() | 0x8040u); }
