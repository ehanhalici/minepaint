// LPARAM isaretcisi yalniz kendi iletisinin kolunda acilir: baska iletinin LPARAM'i MINMAXINFO sayilamaz.
// modul: win_win32
// beklenen: pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "sys/capability.sats"
staload "win_win32/msg_pure.sats"
staload "win_win32/win32.sats"

fn bad{l:addr}(lp: !LParamV(WM_CLOSE, l) | p: ptr(l)):<!wrt> void = let
    prval LpMinMax(pf) = lp
    val () = !p.ptMinTrackSize.x := 1
    prval () = lp := LpMinMax(pf)
in
end
