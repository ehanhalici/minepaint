// S11/G27: vurus girdisinin basinci birim araliktadir (UnitF; kaynagi window/input.sats input_get_pressure: kalem ornegi
// ya da acik fare basinci). Ham float (0, negatif, NaN) verilemez: eskiden canvas `basinc > 0 degilse 0.8` nobetcisiyle
// anlami tahmin ediyordu.
// modul: canvas
// beklenen: cannot be assigned the type \[S2Eapp\(S2Ecst\(NzF\); S2Eapp\(S2Ecst\(neg_int\); S2Eintinf\(1\)\)\)\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "canvas/view_pure.sats"

fn bad(): StrokeInput = stroke_input(10.0f, 10.0f, 0.0f, 0.0f, 0.0f, posf_lit(FL_1()))
