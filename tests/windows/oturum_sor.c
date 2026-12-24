/* tests/windows/oturum_sor.c: Windows'un oturum kapanirken yaptigi ilk is (e2e.py oturum_sorusu): MinePaint penceresine
 * WM_QUERYENDSESSION sorulur. Oturum KAPANMAZ (baska bir program vazgecirmis gibi): program surmeli, ayarlari yazmis olmalidir.
 * Cikis kodu 0: pencere bulundu ve kapanmaya izin verdi. */
#include <windows.h>

int main(void) {
  DWORD_PTR ok = 0;
  HWND h = FindWindowW(NULL, L"MinePaint");
  if (!h) return 2;
  if (!SendMessageTimeoutW(h, WM_QUERYENDSESSION, 0, 0, SMTO_NORMAL, 10000, &ok)) return 3;
  return ok ? 0 : 1;
}
