// G11/G27: sonlanma metrigi her ozyinelemeli cagrida kesin azalmali; azalmayan metrik reddedilir.
// modul: sys
// beklenen: unsolved constraint for termetric being strictly decreasing
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

fun count{n:nat} .<n>. (k: int(n)): int =
    if k = 0 then 0 else count(k)
