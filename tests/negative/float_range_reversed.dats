// G09/G27: kaydirici araligi (ui/sidebar_state.dats get_slider_info) FLit cifti olarak tasinir ve lo < hi STATIK
// kisittir (tam degerler n1/d1 < n2/d2): ters aralik derlenmez, bu yuzden yuzde bolmesinin paydasi (hi - lo) tipte
// pozitiftir. Eskiden "her kolda lo < hi" yalniz yorumdu.
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2Eapp\(S2Ecst\(\*\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn bad(): NzF(1) = posf_span(FL_6(), FL_m2())
