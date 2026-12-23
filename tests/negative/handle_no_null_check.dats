// G07/G27: C tutamaclari assume'suz ve adres indekslidir: XOpenDisplay `[l:agez] DisplayAt(l)` verir, XCloseDisplay
// `{l:agz}` ister. NULL testi (display_isnot_null) yapilmadan acilan ekran kapatilamaz (l > null kanitsiz).
// modul: win
// beklenen: unsolved constraint: .*S2Ecst\(>\).*S2Ecst\(null\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_x11/display_box.sats"
staload "win_x11/x_io.sats"

fn bad(xio: !X_IO): int = XCloseDisplay(xio | XOpenDisplay(the_null_ptr))
