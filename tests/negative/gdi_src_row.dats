// GDI: ySrc sifirdan baska olamaz (koken tartismasi dogmaz; satir secimi bits ile yapilir).
// modul: gfx
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(3\); S2Eintinf\(0\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_win32/hwnd.sats"
staload "surf_cpu_win32/gdi.sats"

// Dogru cagri: 16 x 8 serit, 128 piksel.
fn bad{h,l:agz}{n:int | n >= 128}{a:addr}(
    cio: !WIN_IO(0), dc: !dc_v(h, l), px: !array_v(WinPixel, a, n), size: MUL(8, 16, 128) | p: ptr(l), bits: ptr(a), bi: &DibInfo(16, 8)
):<!exn,!ref,!wrt> int =
    SetDIBitsToDevice(cio, dc, px, size | p, 0, 0, 16UL, 8UL, 0, 3, 0u, 8u, bits, bi, 0u)
