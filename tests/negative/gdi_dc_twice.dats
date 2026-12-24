// GDI: ayni aygit baglami iki kez birakilamaz.
// modul: gfx
// beklenen: linear dynamic variable \[dc.*is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_win32/hwnd.sats"
staload "surf_cpu_win32/gdi.sats"

fn bad{h:agz}(cio: !WIN_IO(0) | w: HwndAt(h)):<!exn,!ref,!wrt> void = let
    val (got | p) = GetDC(cio | w)
in
    if ptr_isnot_null(p) then let
        prval Some_v(dc) = got
        val _ = ReleaseDC(cio, dc | w, p)
        val _ = ReleaseDC(cio, dc | w, p)
    in
    end else let
        prval None_v() = got
    in
    end
end
