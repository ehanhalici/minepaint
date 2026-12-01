// G20/G27 baglama kapisi: -INT_MIN temsil edilemez kanitsiz (prelude) int islemiyle yazilmis; sys/checked_int.cats prelude islemini
// tanimsiz mp_unproved_int_op_* simgesine yonlendirir, birim BAGLANAMAZ (calisma zamani denetimi/exit(70) yolu yok;
// kanitli yol sys/bounded_int.hats). Eski calisma zamani durus testinin (int_neg_overflow_abort) yerine gecer.
// modul: sys
// baglama-reddi: evet
// beklenen: mp_unproved_int_op_neg_int
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val m = ~2147483647 - argc
    val r = ~m
in
    println!("sardi: ", r)
end
