// G09/G27: kayan bolen sys/nzfloat.sats NzF tipindedir: ham bir float (sifir olabilir) nzf_div'e bolen olarak
// verilemez. Bolen yalniz sahibin kuruculariyla (mevcut koruma karsilastirmasi, literal tablosu, kirpma) uretilir;
// tip sahip disinda soyuttur (assume NzF yalniz sys/nzfloat.dats).
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(NzF\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn bad(a: float, x: float): float = nzf_div(a, x)
