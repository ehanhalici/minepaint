/* tests/windows/window_main.c: GERCEK Win32 ile pencere surucusu (run_window.sh; wine64 ya da Windows). driver.dats ile 640x480 pencere acar, olaylari
 * standart ciktiya satir satir yazar; kapatma isteginde ya da sure dolunca kapanir. Cizim yuzeyi yoktur.
 * Kullanim: window_main.exe [saniye]. */
#include <stdio.h>
#include <stdlib.h>
#include "emit.h"

static int g_close;
void drv_line(const char *s) {
  printf("%s\n", s);
  fflush(stdout);
  if (s[0] == 'c' && s[1] == 'l') g_close = 1;
}
void log_error(char *s) { printf("LOG %s\n", s); fflush(stdout); }

int main(int argc, char **argv) {
  DWORD t0 = GetTickCount(), span = (DWORD)(argc > 1 ? atoi(argv[1]) : 30) * 1000;
  void **cell, *d;
  drv_dynload();
  cell = drv_open(640, 480);
  if (!cell) { printf("ACILAMADI\n"); return 1; }
  d = *cell;
  free(cell);
  printf("ACIK q=%d verdict=%d\n", drv_q, drv_verdict);
  fflush(stdout);
  while (!g_close && GetTickCount() - t0 < span) {
    drv_drain(d, (double)(GetTickCount() - t0) / 1000.0);
    Sleep(5);
  }
  drv_close(d);
  printf(g_close ? "KAPANDI\n" : "SURE DOLDU\n");
  return 0;
}
