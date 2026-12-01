(* T004 fikstur: kayan bolme nzfloat sahibi disinda bayraklanmali: float `/` (asiri yuklenmis) ve dogrudan double
   g0float_div. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn fhalf(x: float): float = x / 2.0f

fn dratio(a: double, b: double): double = g0float_div(a, b)

implement main0() = println!(fhalf(3.0f), dratio(1.0, 4.0))
