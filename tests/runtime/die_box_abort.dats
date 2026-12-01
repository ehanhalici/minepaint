// G13/G27: anth_die_box{a:vtype} (kutulu/dogrusal donus) donmez: tek yapilandirilmis olumcul satir + exit(70).
// Olay adi DieEvent'ten gelir (DieFuelDab -> recursion_fuel / dab_loop).
// modul: sys
// beklenen-rc: 70
// beklenen: ^\{"level":"fatal","event":"recursion_fuel","site":"dab_loop"\}$
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
staload "sys/buf.sats"

implement main0(argc, argv) = let
    val t = (if argc > 0 then anth_die_box{Text(8)}(DieFuelDab()) else text_new(8)): Text(8)
    val () = println!("durmadi")
in
    text_free(t)
end
