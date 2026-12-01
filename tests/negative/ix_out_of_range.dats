// G09/G27: Ix(n) disi indeks arrayref'e verilemez (kapasite 8, indeks 8).
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(<\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

val arr = arrayref_make_elt<int>(i2sz(8), 0)

fn bad(): int = let
    val k: Ix(9) = 8
in
    arr[k]
end
