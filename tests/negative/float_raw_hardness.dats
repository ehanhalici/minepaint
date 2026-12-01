// G09/G27: anti-alias en iyi yaricapi (posf_aa_opt) pozitifligi yalniz sertlik [0, 1] (UnitF) ise kanitlar: ham
// sertlik (or. -3 ile r - (1 - h) r / 2 < 0) verilemez; UnitF yalniz unitf_clamp'ten gelir.
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(NzF\); S2Eapp\(S2Ecst\(neg_int\); S2Eintinf\(1\)\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn bad(h: float): NzF(1) = posf_aa_opt(posf_lit(FL_1()), h)
