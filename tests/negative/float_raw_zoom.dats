// G09/G27: tuval zoom'u PosF'tir (tek yazici wheel_zoom: posf_floor/posf_cap; ilk deger posf_lit(FL_1)). Ham bir
// float (0, negatif) kamera hesabina zoom olarak verilemez: eskiden "zoom > 0" yalniz yorumla gerekcelendiriliyordu.
// modul: canvas
// beklenen: The needed term is: S2Eexi\(.*S2Eapp\(S2Ecst\(NzF\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/screen_px.sats"
staload "sys/nzfloat.sats"
staload "canvas/view_pure.sats"

fn bad(): StrokeInput = stroke_input(10.0f, 10.0f, unitf_clamp(0.5f), 0.0f, 0.0f, 0.0f)
