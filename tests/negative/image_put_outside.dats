// CPU arka ucu: goruntu dizisinin disindan sunucuya piksel gonderilemez (x1 <= IMAGE_SIDE tipte).
// modul: x11
// beklenen: unsolved constraint: .*S2Ecst\(<=\); S2EVar\([0-9]+->S2Eintinf\(8193\)\), S2Eintinf\(8192\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "x11/display_box.sats"
staload "x11/image_box.sats"
staload "x11/image.sats"

fn bad(xio: !WIN_IO(0) | d: !Display, win: ulint, gc: !GcBox, px: !ImagePx):<!exn,!ref,!wrt> bool =
    image_put(xio | d, win, gc, px, 0, 0, 8193, 1)
