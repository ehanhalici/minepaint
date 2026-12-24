/* tests/windows/fake/windows.h: src/win_win32'nin baglandigi Win32 yuzunun kucuk kopyasi (win32_harness.c; Linux, ASan + UBSan).
 * Yalniz kullanilan adlar vardir. Turler C'deki adlariyla aynidir (LONG = long, DWORD = unsigned long): Linux'ta 64 bit
 * olduklarindan yapi yerlesimi Windows'unki DEGILDIR; yerlesimi check_c_bindings.py gercek baslikla denetler. Sabitleri
 * tests/windows/check_consts.py hem bu baslikla hem MinGW'ninkiyle karsilastirir. */
#ifndef MP_FAKE_WINDOWS_H
#define MP_FAKE_WINDOWS_H
#include <stddef.h>
#include <stdint.h>
typedef void *HWND, *HINSTANCE, *HMENU, *HICON, *HCURSOR, *HBRUSH, *HANDLE, *DPI_AWARENESS_CONTEXT;
typedef unsigned short WORD, WCHAR, ATOM;
typedef unsigned int UINT, UINT32;
typedef unsigned long DWORD;
typedef long LONG;
typedef int BOOL, INT32;
typedef unsigned long long WPARAM, UINT_PTR, ULONGLONG, UINT64;
typedef long long LPARAM, LRESULT;
typedef const WCHAR *LPCWSTR;
typedef LRESULT (*WNDPROC)(HWND, UINT, WPARAM, LPARAM);
typedef struct { LONG x, y; } POINT;
typedef struct { LONG left, top, right, bottom; } RECT;
typedef struct { HWND hwnd; UINT message; WPARAM wParam; LPARAM lParam; DWORD time; POINT pt; } MSG;
typedef struct { POINT ptReserved, ptMaxSize, ptMaxPosition, ptMinTrackSize, ptMaxTrackSize; } MINMAXINFO;
typedef struct {
  UINT cbSize, style; WNDPROC lpfnWndProc; int cbClsExtra, cbWndExtra; HINSTANCE hInstance; HICON hIcon; HCURSOR hCursor;
  HBRUSH hbrBackground; LPCWSTR lpszMenuName, lpszClassName; HICON hIconSm;
} WNDCLASSEXW;
typedef struct {
  DWORD pointerType; UINT32 pointerId, frameId, pointerFlags; HANDLE sourceDevice; HWND hwndTarget;
  POINT ptPixelLocation, ptHimetricLocation, ptPixelLocationRaw, ptHimetricLocationRaw;
  DWORD dwTime; UINT32 historyCount; INT32 InputData; DWORD dwKeyStates; UINT64 PerformanceCount; int ButtonChangeType;
} POINTER_INFO;
typedef struct { POINTER_INFO pointerInfo; UINT32 penFlags, penMask, pressure, rotation; INT32 tiltX, tiltY; } POINTER_PEN_INFO;
typedef union { void *Buffer; ULONGLONG Alignment; } FILE_SEGMENT_ELEMENT;

#define LOWORD(l) ((WORD)(((uint64_t)(l)) & 0xffff))
#define HIWORD(l) ((WORD)((((uint64_t)(l)) >> 16) & 0xffff))
#define WS_OVERLAPPEDWINDOW 0x00cf0000L
#define CW_USEDEFAULT ((int)0x80000000)
#define SW_SHOWDEFAULT 10
#define SWP_NOSIZE 0x0001
#define SWP_NOMOVE 0x0002
#define SWP_NOZORDER 0x0004
#define SWP_NOACTIVATE 0x0010
#define PM_REMOVE 1
#define CP_UTF8 65001
#define USER_TIMER_MINIMUM 10
#define VK_BACK 0x08
#define VK_RETURN 0x0D
#define VK_SHIFT 0x10
#define VK_ESCAPE 0x1B
#define VK_SPACE 0x20
#define VK_NUMPAD0 0x60
#define VK_NUMPAD9 0x69
#define VK_F4 0x73
#define VK_LCONTROL 0xA2
#define VK_RCONTROL 0xA3
#define VK_RMENU 0xA5
#define IDC_CROSS ((LPCWSTR)32515)
#define DPI_AWARENESS_CONTEXT_SYSTEM_AWARE ((DPI_AWARENESS_CONTEXT)-2)
#define DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 ((DPI_AWARENESS_CONTEXT)-4)
#define WM_SIZE 0x0005
#define WM_KILLFOCUS 0x0008
#define WM_PAINT 0x000F
#define WM_CLOSE 0x0010
#define WM_QUERYENDSESSION 0x0011
#define WM_QUIT 0x0012
#define WM_ERASEBKGND 0x0014
#define WM_ENDSESSION 0x0016
#define WM_GETMINMAXINFO 0x0024
#define WM_NCLBUTTONDOWN 0x00A1
#define WM_KEYDOWN 0x0100
#define WM_KEYUP 0x0101
#define WM_SYSKEYDOWN 0x0104
#define WM_SYSKEYUP 0x0105
#define WM_SYSCOMMAND 0x0112
#define WM_TIMER 0x0113
#define WM_MOUSEMOVE 0x0200
#define WM_LBUTTONDOWN 0x0201
#define WM_LBUTTONUP 0x0202
#define WM_RBUTTONDOWN 0x0204
#define WM_RBUTTONUP 0x0205
#define WM_MBUTTONDOWN 0x0207
#define WM_MBUTTONUP 0x0208
#define WM_MOUSEWHEEL 0x020A
#define WM_XBUTTONDOWN 0x020B
#define WM_XBUTTONUP 0x020C
#define WM_POINTERUPDATE 0x0245
#define WM_POINTERDOWN 0x0246
#define WM_POINTERUP 0x0247
#define WM_POINTERLEAVE 0x024A
#define WM_POINTERCAPTURECHANGED 0x024C
#define WM_TABLET_QUERYSYSTEMGESTURESTATUS 0x02CC
#define WM_DPICHANGED 0x02E0
#define WM_APP 0x8000
#define SC_CLOSE 0xF060
#define SC_KEYMENU 0xF100
#define KF_REPEAT 0x4000
#define MK_LBUTTON 0x0001
#define MK_RBUTTON 0x0002
#define MK_MBUTTON 0x0010
#define WHEEL_DELTA 120
#define PT_TOUCH 2
#define PT_PEN 3
#define POINTER_FLAG_INCONTACT 0x00000004
#define POINTER_MESSAGE_FLAG_INCONTACT 0x00000004
#define POINTER_MESSAGE_FLAG_SECONDBUTTON 0x00000020
#define PEN_FLAG_BARREL 0x00000001
#define PEN_FLAG_INVERTED 0x00000002
#define PEN_FLAG_ERASER 0x00000004
#define PEN_MASK_PRESSURE 0x00000001

BOOL SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT);
HINSTANCE GetModuleHandleW(LPCWSTR);
int MultiByteToWideChar(UINT, DWORD, const char *, int, WCHAR *, int);
HCURSOR LoadCursorW(HINSTANCE, LPCWSTR);
ATOM RegisterClassExW(const WNDCLASSEXW *);
BOOL UnregisterClassW(LPCWSTR, HINSTANCE);
HWND CreateWindowExW(DWORD, LPCWSTR, LPCWSTR, DWORD, int, int, int, int, HWND, HMENU, HINSTANCE, void *);
BOOL DestroyWindow(HWND);
BOOL ShowWindow(HWND, int);
BOOL SetWindowPos(HWND, HWND, int, int, int, int, UINT);
UINT GetDpiForWindow(HWND);
BOOL AdjustWindowRectExForDpi(RECT *, DWORD, BOOL, DWORD, UINT);
LONG GetWindowLongW(HWND, int);
LONG SetWindowLongW(HWND, int, LONG);
BOOL PeekMessageW(MSG *, HWND, UINT, UINT, UINT);
LRESULT DispatchMessageW(const MSG *);
LRESULT DefWindowProcW(HWND, UINT, WPARAM, LPARAM);
BOOL PostMessageW(HWND, UINT, WPARAM, LPARAM);
UINT_PTR SetTimer(HWND, UINT_PTR, UINT, void *);
BOOL KillTimer(HWND, UINT_PTR);
BOOL ValidateRect(HWND, const RECT *);
BOOL GetClientRect(HWND, RECT *);
BOOL ClientToScreen(HWND, POINT *);
HWND GetFocus(void);
HWND GetCapture(void);
HWND SetCapture(HWND);
BOOL ReleaseCapture(void);
short GetKeyState(int);
BOOL GetPointerType(UINT32, DWORD *);
BOOL GetPointerPenInfo(UINT32, POINTER_PEN_INFO *);
BOOL GetPointerPenInfoHistory(UINT32, UINT32 *, POINTER_PEN_INFO *);
#endif
