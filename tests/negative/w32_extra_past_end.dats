// Pencerenin kendi tamsayilari cbWndExtra bayti asamaz.
// modul: win_win32
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/hwnd.sats"
staload "win_win32/win32.sats"

fn bad(cio: !CONN_IO | h: Hwnd):<!exn,!ref,!wrt> lint = GetWindowLongW(cio | h, 8)
