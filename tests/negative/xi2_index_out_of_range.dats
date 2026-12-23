// G09/G27: Xlib dizisinden okuma (win_x11/xlib_copy.sats) indeksi tipte `i < n`'dir; n dizinin kendi sayacidir: n elemanli
// deger dizisinin n. elemani okunamaz (eski xi2_raw.cats airlock_below calisma zamani korumasinin yerine).
// modul: win
// beklenen: unsolved constraint: .*S2Ecst\(<\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_x11/xlib_copy.sats"

fn bad{l:agz}{n:nat}(vals: ptr(l), n: int(n)): double = let
    var d: double
    val cr = xcopy_double_at(d, vals, n, n)
in
    case+ cr of
    | CopyOk() => d
    | CopyOdd() => d
end
