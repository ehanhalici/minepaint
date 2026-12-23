// Herhangi bir iletinin LPARAM'i (numarasi sinanmadan) bellek olarak okunamaz.
// modul: win_win32
// beklenen: pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/msg_pure.sats"
staload "win_win32/win32.sats"

fn bad{m:int}{l:addr}(lp: !LParamV(m, l) | p: ptr(l)):<!wrt> int = let
    prval LpRect(pf) = lp
    val x = !p.left
    prval () = lp := LpRect(pf)
in
    x
end
