// G20/G27 baglama kapisi: isaretli carpma tasmasi kanitsiz (prelude) int islemiyle yazilmis; sys/checked_int.cats prelude islemini
// tanimsiz mp_unproved_int_op_* simgesine yonlendirir, birim BAGLANAMAZ (calisma zamani denetimi/exit(70) yolu yok;
// kanitli yol sys/bounded_int.hats). Eski calisma zamani durus testinin (int_mul_overflow_abort) yerine gecer.
// modul: sys
// baglama-reddi: evet
// beklenen: mp_unproved_int_op_mul_int
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val a = 65535 + argc
    val r = a * a
in
    println!("sardi: ", r)
end
