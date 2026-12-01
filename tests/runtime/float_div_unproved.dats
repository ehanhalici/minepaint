// T004/G27 baglama kapisi: kayan bolme sys/nzfloat.dats disinda prelude islemiyle yazilmis (bolen 0.0f olabilir);
// sys/checked_int.cats prelude'un atspre_g0float_div_* islemlerini tanimsiz mp_unproved_float_op_div_* simgelerine
// yonlendirir, birim BAGLANAMAZ. Kanitli yol: sys/nzfloat.sats nzf_div (bolen NzF(s), s >= 0) / dlit_div.
// modul: sys
// baglama-reddi: evet
// beklenen: mp_unproved_float_op_div_float
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

implement main0(argc, argv) = let
    val d = g0float_sub_float(g0int2float_int_float(argc), 1.0f)
    val r = g0float_div_float(1.0f, d)
in
    println!("baglandi: ", r)
end
