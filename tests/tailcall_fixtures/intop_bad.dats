(* T003 fikstur: cekirdek birimde tasmasi tipte kanitlanmamis int islemi bayraklanmali: indekssiz (g0) toplama ve
   bounded_int.hats disindan dogrudan g1int_sub cagrisi. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

fn g0_add(x: int, y: int): int = x + y

fn raw_sub{i,j:int}(x: int(i), y: int(j)): int(i - j) = g1int_sub_int(x, y)

implement main0() = println!(g0_add(1, 2), raw_sub(5, 3))
