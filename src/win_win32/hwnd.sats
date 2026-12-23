// src/win_win32/hwnd.sats
// Pencere tutamaci (HWND). Soyuttur, `assume` yoktur: degeri yalniz pencereyi acan C baglamasi uretir (win_win32/win32.sats),
// baska yerde uydurulamaz. l = null: pencere acilamadi. Yuzey dizinleri (surf_*_win32) kendi C yuzlerinde bu tipi alir.
abstype HwndAt(l:addr) = ptr(l)
typedef Hwnd = [l:agz] HwndAt(l)
typedef HwndTry = [l:agez] HwndAt(l)

fun hwnd_is_open{l:addr}(h: HwndAt(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
