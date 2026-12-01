(* T001 fikstur: hicbir C ozyinelemesi kalmamali. Kuyruk ozyineleme (birikimli) ve fnx karsilikli kuyruk cifti. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fun fact_acc {n:nat} .<n>. (n: int(n), acc: int): int =
  if n <= 0 then acc else fact_acc(n - 1, acc * n)

fnx ev_t {n:nat} .<n>. (n: int(n)): bool =
  if n <= 0 then true else od_t(n - 1)
and od_t {n:nat} .<n>. (n: int(n)): bool =
  if n <= 0 then false else ev_t(n - 1)

implement main0 () = println! (fact_acc(5, 1), ev_t(4))
