// Kalem gecmisi dizisinden buyuk sayi bildirilemez.
// modul: win_win32
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/win32.sats"

fn bad(cio: !CONN_IO | info: &(@[PenInfo][64])):<!exn,!ref,!wrt> int = let
    var count: uint = 65u
in
    GetPointerPenInfoHistory(cio | 1u, count, info)
end
