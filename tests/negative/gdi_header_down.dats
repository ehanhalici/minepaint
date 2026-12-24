// GDI: baslik alttan yukari (pozitif yukseklik) yazilamaz.
// modul: gfx
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(8\); S2Eapp\(S2Ecst\(neg_int\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_win32/hwnd.sats"
staload "surf_cpu_win32/gdi.sats"

fn bad(bi: &DibInfo(16, 8)):<!wrt> void = bi.bmiHeader.biHeight := 8
