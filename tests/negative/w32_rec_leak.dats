// Olay durumu (kuyruk dizisi) birakilmadan dusurulemez.
// modul: win_win32
// beklenen: linear dynamic variable|needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/w32_pure.sats"

fn bad():<!wrt> void = let
    val r = rec_new()
in
end
