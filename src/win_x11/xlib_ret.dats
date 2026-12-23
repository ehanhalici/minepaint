// src/win_x11/xlib_ret.dats
// Bilgi tasimayan Xlib donuslerinin tek siniflandirmasi ve tek raporu (yuz: win_x11/xlib_ret.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/log_io.sats"
staload "win_x11/x_io.sats"
staload "win_x11/xlib_ret.sats"

// Bilgi tasimayan Xlib donusleri (win_x11/x_io.sats XlibRet): beklenen deger devam, baska deger tipli sonuc; kabuk tek
// satir loglar. XStoreName/XFree/XFreeCursor/XMapWindow/XDefineCursor/XDestroyWindow/XPeekEvent 1, XNextEvent ve
// XCloseDisplay 0 dondurur (libX11 kaynagi).
implement xlib_ret_one(r) =
    if r = 1 then
        XlibRetExpected()
    else
        XlibRetUnexpected()

// r bir C donus degeridir (bayrak degil): beklenen 0 ile karsilastirilip tipli sonuca cevrilir.
implement xlib_ret_zero(r) =
    if r = 0 then
        XlibRetExpected()
    else
        XlibRetUnexpected()

implement report_xlib_ret(logio | f, line) =
    case+ f of
    | XlibRetExpected() => ()
    | XlibRetUnexpected() => log_error(logio | line)
