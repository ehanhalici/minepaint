// src/win_x11/xlib_ret.sats
// Bilgi tasimayan Xlib donusleri (win_x11/x_io.sats XlibRet): beklenen deger devam, baska deger tek log satiri.
staload "sys/log_io.sats"
staload "win_x11/x_io.sats"

fun xlib_ret_one(r: int):<> XlibRet = "ext#xlib_ret_one"
fun xlib_ret_zero(r: int):<> XlibRet = "ext#xlib_ret_zero"
fun report_xlib_ret(logio: !LOG_IO | f: XlibRet, line: string):<!exn,!ref,!wrt> void = "ext#report_xlib_ret"
