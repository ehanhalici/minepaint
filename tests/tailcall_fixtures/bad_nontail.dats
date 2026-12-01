(* T001 fikstur: bu birimin uretilen C'sinde gercek (yigin tuketen) ozyineleme KALMALI.
   Beklenen ihlaller (ATS adi): fact_nt (oz), ev_nt/od_nt (karsilikli, kuyruk degil). *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fun fact_nt {n:nat} .<n>. (n: int(n)): int =
  if n <= 0 then 1 else n * fact_nt(n - 1)

fun ev_nt {n:nat} .<n>. (n: int(n)): int =
  if n <= 0 then 0 else 1 + od_nt(n - 1)
and od_nt {n:nat} .<n>. (n: int(n)): int =
  if n <= 0 then 1 else 1 + ev_nt(n - 1)

implement main0 () = println! (fact_nt(5), ev_nt(4))
