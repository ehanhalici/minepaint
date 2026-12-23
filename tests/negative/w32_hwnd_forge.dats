// Pencere tutamaci herhangi bir adresten uydurulamaz.
// modul: win_win32
// beklenen: mismatch of static terms
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/hwnd.sats"

fn bad{l:agz}(p: ptr(l)):<> Hwnd = p
