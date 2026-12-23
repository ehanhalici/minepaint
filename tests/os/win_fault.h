/* tests/os/win_fault.h: os_win birimlerinin C'si bununla derlenince (yalniz hata ikilileri) Win32 cagrilari win_fault.c'ye
 * gider: gercek islevi cagirir ya da OS_FAULT'taki hatayi uretir. Uretilen C degismez. */
#ifndef WIN_FAULT_H
#define WIN_FAULT_H
#include <stdio.h>
HANDLE ft_timer_create(LPSECURITY_ATTRIBUTES a, LPCWSTR n, DWORD f, DWORD access);
BOOL ft_timer_set(HANDLE t, const LARGE_INTEGER *due, LONG p, PTIMERAPCROUTINE r, LPVOID x, BOOL resume);
DWORD ft_wait(HANDLE h, DWORD ms);
BOOL ft_close(HANDLE h);
BOOL ft_counter(LARGE_INTEGER *t);
BOOL ft_frequency(LARGE_INTEGER *f);
HANDLE ft_std(DWORD id);
BOOL ft_write(HANDLE h, LPCVOID b, DWORD n, LPDWORD w, LPOVERLAPPED o);
void ft_debug(LPCSTR s);
int ft_fflush(FILE *f);
int ft_commit(int d);
int ft_fclose(FILE *f);
BOOL ft_move(LPCWSTR a, LPCWSTR b, DWORD f);
#ifndef WIN_FAULT_SELF
#undef CreateWaitableTimerExW
#define CreateWaitableTimerExW ft_timer_create
#define SetWaitableTimer ft_timer_set
#define WaitForSingleObject ft_wait
#define CloseHandle ft_close
#define QueryPerformanceCounter ft_counter
#define QueryPerformanceFrequency ft_frequency
#define GetStdHandle ft_std
#define WriteFile ft_write
#define OutputDebugStringA ft_debug
#define fflush ft_fflush
#define _commit ft_commit
#define fclose ft_fclose
#define MoveFileExW ft_move
#endif
#endif
