/* tests/os/win_std.c: Windows'ta kosan os testlerinin acilisi (YALNIZ test; programdan once kosar).
 * - stdout ikili kiptedir: println'in `\n`i `\r\n` olmasin, cikti POSIX'inkiyle bayt bayt karsilastirilsin;
 * - APPDATA, OS_APPDATA'dan kurulur ("-": tanimsiz, "=": bos): wine APPDATA'yi kayit defterinden kurar, disaridan verileni ezer. */
#include <fcntl.h>
#include <wchar.h>

__attribute__((constructor)) static void win_std(void) {
  static wchar_t dir[32768];
  _setmode(1, _O_BINARY);
  DWORD n = GetEnvironmentVariableW(L"OS_APPDATA", dir, 32768);
  if (n > 0 && n < 32768) SetEnvironmentVariableW(L"APPDATA", wcscmp(dir, L"-") == 0 ? NULL : wcscmp(dir, L"=") == 0 ? L"" : dir);
}
