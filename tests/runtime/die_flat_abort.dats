// G13/G27: anth_die_flat<a> (duz vt@ype donus) donmez: tek yapilandirilmis olumcul satir + exit(70).
// modul: sys
// beklenen-rc: 70
// beklenen: ^\{"level":"fatal","event":"contract_violation","site":""\}$
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"

implement main0(argc, argv) = let
    val p = (if argc > 0 then anth_die_flat<@(int, int)>(DieContractViolation()) else @(1, 2)): @(int, int)
in
    println!("durmadi: ", p.0)
end
