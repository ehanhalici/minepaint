// G09/G27: birim aralik sinifi UnitF = NzF(~1) (sertlik kirpmasi unitf_clamp) sifir icerir: bolen olarak verilemez
// (nzf_div s >= 0 ister). Anti-alias paydasi bu yuzden posf_aa_opt / posf_plus_half (NzF(1)) ile kurulur.
// modul: sys
// beklenen: unsolved constraint: C3NSTRprop\(C3TKmain\(\); S2Eapp\(S2Ecst\(>=\); S2EVar\([0-9]+->S2Eapp\(S2Ecst\(neg_int\); S2Eintinf\(1\)\)\), S2Eintinf\(0\)\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn bad(a: float, h: float): float = nzf_div(a, unitf_clamp(h))
