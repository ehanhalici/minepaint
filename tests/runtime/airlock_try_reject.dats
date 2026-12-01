// G14/G27: nat_try / ix_try saf ayristiricilardir: ret gorunur `@(false, 0)`dir, surec DURMAZ.
// modul: sys
// beklenen-rc: 0
// beklenen: ^try_reject ok$
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"

// argc (C int) bir kez [1, 1000] araligina ayristirilir; tamsayi aritmetigi kanitli islemlerledir (G20).
implement main0(argc, argv) = let
    val a = (if argc <= 1000 then argc else 1): [a:pos | a <= 1000] int(a)
    val neg = 0 - 5 * a
    val (n_ok, n_v) = nat_try(neg)
    val (z_ok, z_v) = nat_try(0)
    val (i_lo, i_lo_v) = ix_try(neg, 5)
    val (i_hi, i_hi_v) = ix_try(5 * a, 5)
    val (i_in, i_in_v) = ix_try(4 * a, 5)
    val good =
        (not n_ok)
            && n_v = 0
            && z_ok
            && z_v = 0
            && (not i_lo)
            && i_lo_v = 0
            && (not i_hi)
            && i_hi_v = 0
            && i_in
            && i_in_v = 4
in
    if good then
        prerrln!("try_reject ok")
    else
        (prerrln!("try_reject YANLIS"); exit(1))
end
