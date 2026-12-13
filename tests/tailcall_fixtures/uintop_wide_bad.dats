(* T003u fikstur: muafiyet adin kendisine degil kaynagina baglidir: bounded_uint.hats'in kanitli `_uint32` adina elle
   yazilmis bir baglama da bayraklanmali; g0 size_t cikarma ve ulint bolme de. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun raw_uadd32(x: uint, y: uint): uint = "mac#atspre_g0uint_add_uint32"

fn z_sub(x: size_t, y: size_t): size_t = g0uint_sub_size(x, y)

fn ul_div(x: ulint, y: ulint): ulint = g0uint_div_ulint(x, y)

implement main0() = println!(raw_uadd32(1u, 2u), z_sub(i2sz(5), i2sz(3)), ul_div(8UL, 2UL))
