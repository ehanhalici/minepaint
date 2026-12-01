(* T004 fikstur: kayan bolme yalniz sahibin tipli yuzunden (sys/nzfloat.sats nzf_div + posf_lit): hicbir bayrak
   beklenmez. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn fhalf(x: float): float = nzf_div(x, posf_lit(FL_2()))

implement main0() = println!(fhalf(3.0f))
