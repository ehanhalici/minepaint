// src/win_win32/win_state.sats
// Win32 arka ucunun durumu (win/win.sats tipleri). Saydam datavtype'lardir (assume yok): tutamaclari yalniz C baglamalari
// uretir. Yuzey dizinleri yalniz WinIdState'i ve W32_CONN'un ilk alanini okur.
staload "win_win32/hwnd.sats"
staload "win_win32/conn_state.sats"

datavtype WinLinkState = W32_LINK of (LinkRec)

// Pencere bicimi yoktur: takas zinciri ve GDI goruntusu pencerenin bicimine bakmaz.
datavtype WinCfgState = W32_CFG of ()

// l = null yalniz pencere acilamadiysa (WinOpened.ok = false).
typedef WinIdState = @{hwnd = HwndTry}

datavtype WinConnState = W32_CONN of (WinIdState, ConnRec)

typedef WinRawState = RawMsg
