// src/win_win32/conn_state.sats
// Win32 arka ucunun kendi kayitlari (win_win32/win_state.sats): baglanti, olay durumu, okunmus ileti. Yalniz win_win32 kullanir.
staload "win_win32/win32.sats"
staload "win_win32/w32_pure.sats"

// inst: pencere sinifinin kayitli oldugu modul (GetModuleHandleW).
typedef LinkRec = @{inst = ptr}

// st: butun olay durumu (saf adimlar). one, hist: kalem okuma tamponlari (acilista bir kez; olay basina tahsis yok).
vtypedef Conn(h:int, n:int) = @{inst = ptr, st = W32Rec(h, n), one = PenInfo, hist = arrayptr(PenInfo, PEN_HIST)}
vtypedef ConnRec = [h:nat][n:qix | h <= n] Conn(h, n)

// Okunan olay W32Rec.cur'dadir: ham deger tasinmaz (win_wl ile ayni).
typedef RawMsg = int
