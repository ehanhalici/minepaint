// G09/G27: yaricap/oran bolenleri NzF'tir; NzF yalniz sahipte (sys/nzfloat.dats) float'tir. Disarida ham float'tan
// NzF uydurulamaz (tip tanimi gorunmez): yaricap ancak clamp_radius (posf_clamp) ya da mevcut koruma kurucusundan
// gelir.
// modul: draw_engine
// beklenen: The needed term is: S2Eapp\(S2Ecst\(NzF\); S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn forge(r: float): NzF(1) = r
