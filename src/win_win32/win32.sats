// src/win_win32/win32.sats
// Win32 pencere arka ucunun C siniri: user32 ve kernel32. Baska dosya bu islevlere baglanmaz (G16). Pencereye dokunan her cagri
// CONN_IO'yu odunc alir; surecin DPI kipi ve modul tutamaci baglantidan once okunur (kanit ondan sonra dogar).
//
// Her yapinin yalniz kullanilan alanlari bildirilir; ad, genislik ve isaret B008 ile gercek basliga karsi denetlenir. islev parametrelerinde DWORD -> ulint, LONG -> lint
// (Windows'ta 32 bit); yapi alanlarinda uint, int; UINT -> uint, WPARAM -> ullint, LPARAM/LRESULT -> llint.
//
// GUVENILEN (Windows'un belgelenmis sozlesmesi; tests/proofs/ASSUMPTIONS.md):
//   * pencere islevi yalniz bizim is parcacigimizda, bir Win32 cagrisinin icinden cagrilir: CONN_IO cagiranindir;
//   * WM_GETMINMAXINFO'da LPARAM yazilabilir bir MINMAXINFO'nun, WM_DPICHANGED'de bir RECT'in adresidir (LParamV);
//   * GetPointerPenInfoHistory diziye en cok *count oge yazar; en yenisi bastadir.
staload "sys/capability.sats"
staload "win_win32/hwnd.sats"
staload "win_win32/msg_pure.sats"
staload "win_win32/w32_pure.sats"

stadef CONN_IO = WIN_IO(0)

// --- Sabitler (degerleri B007 ile denetlenir) ---
macdef WINDOW_STYLE = $extval(ulint, "WS_OVERLAPPEDWINDOW")
macdef USE_DEFAULT = $extval(int, "CW_USEDEFAULT")
macdef SHOW_DEFAULT = $extval(int, "SW_SHOWDEFAULT")
macdef POS_RESIZE = $extval(uint, "(SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE)")
macdef POS_PLACE = $extval(uint, "(SWP_NOZORDER | SWP_NOACTIVATE)")
macdef REMOVE_MSG = $extval(uint, "PM_REMOVE")
macdef UTF8 = $extval(uint, "CP_UTF8")
macdef WIDE_ZERO = $extval(usint, "0")
macdef TICK_MIN = $extval(uint, "USER_TIMER_MINIMUM")
// WM_TABLET_QUERYSYSTEMGESTURESTATUS cevabi (tpcshrd.h): basili tutunca sag tik, geri bildirim halkalari ve firlatma kapali.
macdef GESTURES_OFF = $extval(llint, "(0x00000001 | 0x00000008 | 0x00000010 | 0x00010000)")
macdef VKEY_SHIFT = $extval(int, "VK_SHIFT")
macdef VKEY_LCONTROL = $extval(int, "VK_LCONTROL")
macdef VKEY_RCONTROL = $extval(int, "VK_RCONTROL")
macdef VKEY_RMENU = $extval(int, "VK_RMENU")
// Adres bicimli sabitler (bellek gostermezler): her birinin statik adi vardir, yalniz kendi islevine verilebilir.
stacst idc_cross: addr
stacst dpi_per_monitor: addr
stacst dpi_system: addr
macdef CURSOR_CROSS = $extval(ptr(idc_cross), "(LPCWSTR)IDC_CROSS")
macdef DPI_PER_MONITOR = $extval(ptr(dpi_per_monitor), "DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2")
macdef DPI_SYSTEM = $extval(ptr(dpi_system), "DPI_AWARENESS_CONTEXT_SYSTEM_AWARE")

// --- Yapilar ---
typedef Point = $extype_struct "POINT" of { x = int, y = int }
typedef Rect = $extype_struct "RECT" of { left = int, top = int, right = int, bottom = int }
typedef Msg = $extype_struct "MSG" of { hwnd = ptr, message = uint, wParam = ullint, lParam = llint, time = uint }
typedef MinMaxInfo = $extype_struct "MINMAXINFO" of { ptMinTrackSize = Point }
typedef PointerInfo = $extype_struct "POINTER_INFO" of {
    pointerFlags = uint, ptPixelLocation = Point, dwTime = uint, historyCount = uint
}
typedef PenInfo = $extype_struct "POINTER_PEN_INFO" of {
    pointerInfo = PointerInfo, penFlags = uint, penMask = uint, pressure = uint
}
// Isaretcinin 64 bit tamsayi bicimi icin winnt.h'nin birlesimi (Buffer ve Alignment AYNI sekiz bayttir): pencere islevi LPARAM'i
// isaretci olarak alir, DefWindowProcW'ye tamsayi olarak geri verir (win_win32/proc.dats). Ters yon (tamsayidan adres) yoktur.
typedef PtrWord = $extype_struct "FILE_SEGMENT_ELEMENT" of { Buffer = ptr, Alignment = ullint }

// --- Sozcukler (minwindef.h LOWORD, HIWORD: WORD 16 bit isaretsizdir; int'e genisler) ---
fun wparam_lo(v: ullint):<> Word16 = "mac#LOWORD"
fun wparam_hi(v: ullint):<> Word16 = "mac#HIWORD"
fun lparam_lo(v: llint):<> Word16 = "mac#LOWORD"
fun lparam_hi(v: llint):<> Word16 = "mac#HIWORD"

// --- Pencere islevi ---
// LPARAM'in gosterdigi bellek, ileti numarasiyla indeksli: yalniz iki ileti bizim okudugumuz bir yapi tasir, otekilerde bir sey
// iddia edilmez (acilmasi derleme hatasidir).
dataview LParamV(int, addr) =
    | {l:addr} LpMinMax(WM_GETMINMAXINFO, l) of (MinMaxInfo @ l)
    | {l:addr} LpRect(WM_DPICHANGED, l) of (Rect @ l)
    | {m:int | m != WM_GETMINMAXINFO; m != WM_DPICHANGED}{l:addr} LpOpaque(m, l) of ()

// Programdaki TEK islev gostericisi: RegisterClassExW'ye verilir, Windows cagirir (win_win32/proc.dats).
typedef WndProcFn = {m:nat}{l:addr} (!CONN_IO, !LParamV(m, l) | HwndTry, uint(m), ullint, ptr(l)) -<fun,!exn,!ref,!wrt> llint
fun w32_wndproc{m:nat}{l:addr}(
    cio: !CONN_IO, lp: !LParamV(m, l) | h: HwndTry, m: uint(m), w: ullint, p: ptr(l)
):<!exn,!ref,!wrt> llint = "ext#w32_wndproc"

typedef WndClass = $extype_struct "WNDCLASSEXW" of {
    cbSize = uint, style = uint, lpfnWndProc = WndProcFn, cbClsExtra = int, cbWndExtra = int, hInstance = ptr, hIcon = ptr, hCursor = ptr,
    hbrBackground = ptr, lpszMenuName = ptr, lpszClassName = ptr, hIconSm = ptr
}
macdef WNDCLASS_BYTES = $extval(uint, "sizeof(WNDCLASSEXW)")

fun DefWindowProcW{m:int}{l:addr}(
    cio: !CONN_IO, lp: !LParamV(m, l) | h: HwndTry, m: uint(m), w: ullint, l: ullint
):<!exn,!ref,!wrt> llint = "mac#DefWindowProcW"

// Istemci boyutu -> bizim bicimdeki pencerenin dis boyutu, `dpi` olceginde (win_win32/proc.dats).
fun outer_size(cio: !CONN_IO | s: Size, dpi: uint):<!exn,!ref,!wrt> Size = "ext#w32_outer_size"

// --- Surec ve sinif ---
fun SetProcessDpiAwarenessContext{l:addr | l == dpi_per_monitor || l == dpi_system}(c: ptr(l)):<!exn,!ref,!wrt> int = "mac#SetProcessDpiAwarenessContext"
fun GetModuleHandleW(name: ptr(null)):<!exn,!ref,!wrt> ptr = "mac#GetModuleHandleW"
// Donus: yazilan sozcuk sayisi (NUL dahil), 0 hata.
fun MultiByteToWideChar{l:addr}{n:pos}(
    pf: !array_v(usint, l, n) | page: uint, flags: ulint, s: string, len: int(~1), out: ptr(l), cap: int(n)
):<!exn,!ref,!wrt> int = "mac#MultiByteToWideChar"
fun LoadCursorW(cio: !CONN_IO | inst: ptr(null), name: ptr(idc_cross)):<!exn,!ref,!wrt> ptr = "mac#LoadCursorW"
fun RegisterClassExW(cio: !CONN_IO | c: &WndClass):<!exn,!ref,!wrt> usint = "mac#RegisterClassExW"
fun UnregisterClassW{l:addr}{n:pos}(
    cio: !CONN_IO, pf: !array_v(usint, l, n) | name: ptr(l), inst: ptr
):<!exn,!ref,!wrt> int = "mac#UnregisterClassW"

// --- Pencere ---
fun CreateWindowExW{lc,lt:addr}{n,k:pos}(
    cio: !CONN_IO, pc: !array_v(usint, lc, n), pt: !array_v(usint, lt, k) |
    ex: ulint, cls: ptr(lc), title: ptr(lt), style: ulint, x: int, y: int, w: int, h: int, parent: ptr(null), menu: ptr(null), inst: ptr, param: ptr(null)
):<!exn,!ref,!wrt> HwndTry = "mac#CreateWindowExW"
fun DestroyWindow(cio: !CONN_IO | h: Hwnd):<!exn,!ref,!wrt> int = "mac#DestroyWindow"
fun ShowWindow(cio: !CONN_IO | h: Hwnd, how: int):<!exn,!ref,!wrt> int = "mac#ShowWindow"
fun SetWindowPos(cio: !CONN_IO | h: HwndTry, after: ptr(null), x: int, y: int, w: int, h: int, flags: uint):<!exn,!ref,!wrt> int = "mac#SetWindowPos"
fun GetDpiForWindow(cio: !CONN_IO | h: HwndTry):<!exn,!ref,!wrt> uint = "mac#GetDpiForWindow"
fun AdjustWindowRectExForDpi(cio: !CONN_IO | r: &Rect, style: ulint, menu: int(0), ex: ulint, dpi: uint):<!exn,!ref,!wrt> int = "mac#AdjustWindowRectExForDpi"
// Pencerenin kendi iki tamsayisi (cbWndExtra): en kucuk istemci boyutu. Yer tipte sinirlidir.
#define EXTRA_BYTES 8
#define EXTRA_MIN_W 0
#define EXTRA_MIN_H 4
typedef ExtraAt = [i:nat | i + 4 <= EXTRA_BYTES] int(i)
fun GetWindowLongW(cio: !CONN_IO | h: HwndTry, i: ExtraAt):<!exn,!ref,!wrt> lint = "mac#GetWindowLongW"
fun SetWindowLongW(cio: !CONN_IO | h: HwndTry, i: ExtraAt, v: lint):<!exn,!ref,!wrt> lint = "mac#SetWindowLongW"

// --- Iletiler ---
// Donus sifirdan farkliysa ileti yazilmistir; degilse degisken eski degerindedir.
fun PeekMessageW(cio: !CONN_IO | m: &Msg, h: ptr(null), lo: uint(0), hi: uint(0), how: uint):<!exn,!ref,!wrt> int = "mac#PeekMessageW"
fun DispatchMessageW(cio: !CONN_IO | m: &Msg):<!exn,!ref,!wrt> llint = "mac#DispatchMessageW"
fun PostMessageW(cio: !CONN_IO | h: HwndTry, m: uint, w: ullint, l: llint(0)):<!exn,!ref,!wrt> int = "mac#PostMessageW"
fun SetTimer(cio: !CONN_IO | h: HwndTry, id: ullint, ms: uint, f: ptr(null)):<!exn,!ref,!wrt> ullint = "mac#SetTimer"
fun KillTimer(cio: !CONN_IO | h: HwndTry, id: ullint):<!exn,!ref,!wrt> int = "mac#KillTimer"
fun ValidateRect(cio: !CONN_IO | h: HwndTry, r: ptr(null)):<!exn,!ref,!wrt> int = "mac#ValidateRect"

// --- Pencerenin o anki durumu ---
fun GetClientRect(cio: !CONN_IO | h: HwndTry, r: &Rect):<!exn,!ref,!wrt> int = "mac#GetClientRect"
fun ClientToScreen(cio: !CONN_IO | h: HwndTry, p: &Point):<!exn,!ref,!wrt> int = "mac#ClientToScreen"
fun GetFocus(cio: !CONN_IO | ):<!exn,!ref,!wrt> ptr = "mac#GetFocus"
fun GetCapture(cio: !CONN_IO | ):<!exn,!ref,!wrt> ptr = "mac#GetCapture"
fun SetCapture(cio: !CONN_IO | h: HwndTry):<!exn,!ref,!wrt> ptr = "mac#SetCapture"
fun ReleaseCapture(cio: !CONN_IO | ):<!exn,!ref,!wrt> int = "mac#ReleaseCapture"
fun GetKeyState(cio: !CONN_IO | vk: int):<!exn,!ref,!wrt> sint = "mac#GetKeyState"
// Iki tutamac ayni pencere mi.
fun hwnd_is(h: HwndTry, p: ptr):<> bool = "mac#atspre_eq_ptr0_ptr0"

// --- Kalem (Windows Ink) ---
// POINTER_INPUT_TYPE bir DWORD'dur: Windows'ta `unsigned long` 32 bittir.
fun GetPointerType(cio: !CONN_IO | id: uint, kind: &ulint):<!exn,!ref,!wrt> int = "mac#GetPointerType"
fun GetPointerPenInfo(cio: !CONN_IO | id: uint, info: &PenInfo):<!exn,!ref,!wrt> int = "mac#GetPointerPenInfo"
// Yalniz historyCount > 1 iken cagrilir (wine64 11'de bu islev yoktur; orada GetPointerPenInfo da bostur, buraya gelinmez).
// Dizi onceden doludur (acilista): islevin yazmadigi oge de tanimlidir.
fun GetPointerPenInfoHistory{n:pos}(
    cio: !CONN_IO | id: uint, count: &uint(n) >> uint, info: &(@[PenInfo][n])
):<!exn,!ref,!wrt> int = "mac#GetPointerPenInfoHistory"
