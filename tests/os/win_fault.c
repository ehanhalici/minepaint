/* tests/os/win_fault.c: OS_FAULT'ta adi gecen Win32 cagrisi basarisiz olur (YALNIZ test); gerisi gercek isleve gider.
 * OS_DEBUG_OUT: OutputDebugStringA'nin metni bu dosyaya eklenir; cikista acik kalan zamanlayici da oraya yazilir. */
#define WIN_FAULT_SELF
#include "win_fault.h"
#include <stdlib.h>
#include <string.h>

static int timers;
static int on(const char *name) {
  const char *f = getenv("OS_FAULT");
  return f && strcmp(f, name) == 0;
}
void ft_debug(LPCSTR s) {
  const char *p = getenv("OS_DEBUG_OUT");
  FILE *f = p ? fopen(p, "ab") : NULL;
  if (f) fputs(s, f), fclose(f);
}
static void at_end(void) { if (timers != 0) ft_debug("ACIK ZAMANLAYICI\n"); }
__attribute__((constructor)) static void start(void) { atexit(at_end); }

HANDLE ft_timer_create(LPSECURITY_ATTRIBUTES a, LPCWSTR n, DWORD f, DWORD access) {
  if (on("timer")) return NULL;
  HANDLE t = CreateWaitableTimerExW(a, n, f, access);
  timers += t != NULL;
  return t;
}
BOOL ft_timer_set(HANDLE t, const LARGE_INTEGER *due, LONG p, PTIMERAPCROUTINE r, LPVOID x, BOOL resume) {
  return on("timer_set") ? FALSE : SetWaitableTimer(t, due, p, r, x, resume);
}
DWORD ft_wait(HANDLE h, DWORD ms) { return on("timer_wait") ? WAIT_FAILED : WaitForSingleObject(h, ms); }
BOOL ft_close(HANDLE h) { timers--; return CloseHandle(h) && !on("timer_close"); }
BOOL ft_counter(LARGE_INTEGER *t) {
  if (on("counter")) return FALSE;
  BOOL r = QueryPerformanceCounter(t);
  if (on("counter_negative")) t->QuadPart = -1;
  return r;
}
BOOL ft_frequency(LARGE_INTEGER *f) {
  if (on("frequency")) return FALSE;
  BOOL r = QueryPerformanceFrequency(f);
  if (on("frequency_zero")) f->QuadPart = 0;
  return r;
}
HANDLE ft_std(DWORD id) { return on("stderr_null") ? NULL : on("stderr_invalid") ? INVALID_HANDLE_VALUE : GetStdHandle(id); }
BOOL ft_write(HANDLE h, LPCVOID b, DWORD n, LPDWORD w, LPOVERLAPPED o) {
  *w = 0;
  if (on("write")) return FALSE;
  if (on("write_stall")) return TRUE;
  return WriteFile(h, b, on("write_partial") && n > 3 ? 3 : n, w, o);
}
int ft_fflush(FILE *f) { return on("flush") ? EOF : fflush(f); }
int ft_commit(int d) { return on("sync") ? -1 : _commit(d); }
int ft_fclose(FILE *f) { int r = fclose(f); return on("close") ? EOF : r; }
BOOL ft_move(LPCWSTR a, LPCWSTR b, DWORD f) { return on("move") ? FALSE : MoveFileExW(a, b, f); }
