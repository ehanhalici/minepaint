// G13/G27: airlock_nat negatif girdide sessizce kirpmaz; yapilandirilmis satir yazip durur.
// modul: sys
// beklenen-rc: 70
// beklenen: "event":"airlock_nat","status":"failed","value":-1
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"

implement main0(argc, argv) = let
    val n = airlock_nat(argc - 2)
in
    println!("durmadi: ", n)
end
