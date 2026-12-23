// Genis carpim: sonucun 2^53 icinde kaldigi kanitlanmadan 64 bit carpim yapilamaz.
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(<=\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

fn bad{i,j,p:int}(pf: MUL(i, j, p) | x: int(i), y: int(j)):<> llint(p) = wide_mul(pf | x, y)
