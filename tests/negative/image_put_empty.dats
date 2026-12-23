// CPU arka ucu: bos dikdortgen gonderilemez (XPutImage'a 0 genislik verilmez; x0 < x1 tipte).
// modul: x11
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(4\)\), S2EVar\([0-9]+->S2Eintinf\(4\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "x11/display_box.sats"
staload "x11/image_box.sats"
staload "x11/image.sats"

fn bad(
    xio: !WIN_IO(0) | d: !Display, win: ulint, gc: !GcBox, px: !ImagePx(4000), dm: ImageDim(100, 40, 4000)
):<!exn,!ref,!wrt> bool =
    image_put(xio | d, win, gc, px, dm, 4, 0, 4, 1)
