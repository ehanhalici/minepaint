// G14/G27: nat_try / ix_try saf ayristiricilardir: ret gorunur `@(false, 0)`dir, surec DURMAZ (airlock_nat'in aksine).
// modul: sys
// beklenen-rc: 0
// beklenen: ^try_reject ok$
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

implement main0(argc, argv) = let
    val neg = 0 - 5 * argc
    val (n_ok, n_v) = nat_try(neg)
    val (z_ok, z_v) = nat_try(0)
    val (i_lo, i_lo_v) = ix_try(neg, 5)
    val (i_hi, i_hi_v) = ix_try(5 * argc, 5)
    val (i_in, i_in_v) = ix_try(4 * argc, 5)
    val good =
        (not n_ok) && n_v = 0 && z_ok && z_v = 0 && (not i_lo) && i_lo_v = 0 && (not i_hi) && i_hi_v = 0
        && i_in && i_in_v = 4
in
    if good then prerrln!("try_reject ok") else (prerrln!("try_reject YANLIS"); exit(1))
end
