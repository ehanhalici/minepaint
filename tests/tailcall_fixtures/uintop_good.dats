(* T003u fikstur: prelude imzasinda kanitli g1 isaretsiz islemler (sub: i >= j, pred: i > 0, div/mod: j > 0),
   tasmayan karsilastirma / bit islemleri ve sys/bounded_uint.hats kanitli ilkelleri (kaynagi hats: muaf):
   hicbir T003u bayragi beklenmez. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_uint.hats"

fn z_sub{i,j:int | i >= j}(x: size_t(i), y: size_t(j)): size_t(i - j) = g1uint_sub_size(x, y)

fn z_pred{i:pos}(x: size_t(i)): size_t(i - 1) = g1uint_pred_size(x)

fn u_div{i:int}{j:pos}(x: uint(i), y: uint(j)): uint = g1uint_div_uint(x, y)

fn u_mod{i:int}{j:pos}(x: uint(i), y: uint(j)): [r:nat | r < j] uint(r) = g1uint_mod_uint(x, y)

fn u_bit(x: uint, m: uint): bool = g0uint_land_uint(x, m) != 0u

fn u_mul{r:nat | r < 1000000}(r: uint(r)): uint(r * 1000) = bounded_umul(r, 1000u)

fn u_onebit{s:nat | s < 8}(s: int(s)): [r:pos] uint(r) = bounded_ubit(s)

fn z_next{i:nat | i < 4096}(x: size_t(i)): size_t(i + 1) = bounded_zsucc(x)

fn u_add{i,j:nat | i <= 1000; j <= 1000}(x: uint(i), y: uint(j)): uint(i + j) = bounded_uadd(x, y)

implement main0() = println!(z_sub(i2sz(5), i2sz(3)), z_pred(i2sz(2)), u_div(7u, 2u), u_mod(7u, 2u), u_bit(3u, 1u),
                             u_mul(7u), u_onebit(3), z_next(i2sz(4)), u_add(1u, 2u))
