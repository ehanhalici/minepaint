// E01: durum guncelleyen cekirdek (:<!wrt>) paylasilan ref okuyamaz (ref etkisi): durum cagirandan gecirilir.
// modul: sys
// beklenen: disallowed effects may be incurred: \[ref\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn bad(r: ref(int), acc: &int):<!wrt> void = acc := !r
