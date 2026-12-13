(* T003u fikstur: cekirdek birimde tasmasi/sarmasi tipte kanitlanmamis isaretsiz islem bayraklanmali: indekssiz (g0)
   uint toplama, ulint carpma, uint sola kaydirma ve sinirsiz g1uint_succ (size_t). *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn u_add(x: uint, y: uint): uint = g0uint_add_uint(x, y)

fn ul_mul(x: ulint, y: ulint): ulint = g0uint_mul_ulint(x, y)

fn u_shl{s:nat}(x: uint, s: int(s)): uint = g0uint_lsl_uint(x, s)

fn z_succ{i:int}(x: size_t(i)): size_t(i + 1) = g1uint_succ_size(x)

implement main0() = println!(u_add(1u, 2u), ul_mul(3UL, 4UL), u_shl(1u, 3), z_succ(i2sz(5)))
