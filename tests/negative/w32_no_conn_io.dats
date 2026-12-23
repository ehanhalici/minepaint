// Win32 cagrisi baglanti kaniti (CONN_IO) olmadan yapilamaz.
// modul: win_win32
// beklenen: proof arity mismatch
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/hwnd.sats"
staload "win_win32/win32.sats"

fn bad(h: Hwnd):<!exn,!ref,!wrt> int = DestroyWindow(h)
