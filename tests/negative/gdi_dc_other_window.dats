// GDI: baglam, alindigi pencereden baskasiyla birakilamaz.
// modul: gfx
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Evar\(k.*S2Evar\(h
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_win32/hwnd.sats"
staload "surf_cpu_win32/gdi.sats"

fn bad{h,k:agz | h != k}(cio: !WIN_IO(0) | w: HwndAt(h), v: HwndAt(k)):<!exn,!ref,!wrt> void = let
    val (got | p) = GetDC(cio | w)
in
    if ptr_isnot_null(p) then let
        prval Some_v(dc) = got
        val _ = ReleaseDC(cio, dc | v, p)
    in
    end else let
        prval None_v() = got
    in
    end
end
