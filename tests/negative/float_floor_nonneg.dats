// G09/G27: sys/nzfloat.sats float_floor_try sonucu tipte [-m, m]'dir (taban negatife iner): sonuc tipte [0, m] diye
// kullanilamaz (negatif kesirde -1). Aralik daraltma yalniz cagiranin acik karsilastirmasiyla yapilir.
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(<=\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/nzfloat.sats"

fn bad(x: float):<> natLte(100) = let
    val @(ok, k) = float_floor_try(x, 100)
in
    k
end
