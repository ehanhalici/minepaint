// src/win_wl/win_state.sats
// Wayland arka ucunun durumu (win/win.sats tipleri): soket, gelen taniticilar ve saf durum kaydi. Saydam bir datavtype'tir
// (assume yok): soket taniticisini yalniz win_wl/posix.sats uretir, yani baska modulde uydurulamaz.
staload "win_wl/posix.sats"
staload "win_wl/sock.sats"
staload "win_wl/wl_pure.sats"

datavtype WinLinkState = {i:nat} WL_LINK of (FdAt(i) (* soket *), FdQ (* gelen taniticilar *), WlRec)

// Pencere bicimi yoktur: tampon bicimi (XRGB8888) protokolde zorunludur.
datavtype WinCfgState = WL_CFG of ()
// Yuzey, rol ve imlec numaralari kayittadir (WlRec ids).
typedef WinIdState = @{shown = bool}

vtypedef WinConnState = WinLinkState
// Okunan olay kayittadir (WlRec cur: win_next yazar, win_decode ve win_pen_sample okur); ham deger tasinmaz.
typedef WinRawState = int
