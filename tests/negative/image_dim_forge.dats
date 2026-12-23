// CPU arka ucu: goruntunun boyutu dizinin boyundan buyuk iddia edilemez (ImageDim: n = h w kaniti).
// modul: win
// beklenen: unsolved constraint: .*S2Eeqeq
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win/image_box.sats"

fn bad():<> ImageDim(100, 41, 4000) = let
    prval pf = mul_make{40,100}()
in
    @(pf | 100, 41)
end
