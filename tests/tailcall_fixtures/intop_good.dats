(* T003 fikstur: cekirdek birimde yalniz sinirli islemler (bounded_int.hats): hicbir bayrak beklenmez. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

fn slot{h:nat | h < 8}{i:nat | i < 65}(h: int(h), i: int(i)): [s:nat | s < 520] int(s) = h * 65 + i

fun count{i:nat | i <= 10} .<10-i>. (i: int(i), acc: int): int =
    if i < 10 then count(i + 1, acc) else acc

implement main0() = println!(slot(3, 4), count(0, 0), ~1)
