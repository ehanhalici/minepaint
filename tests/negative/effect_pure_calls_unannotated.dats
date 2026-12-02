// E01: saf (:<>) fonksiyon annotasyonsuz (varsayilan: tum etkiler) bir fonksiyonu cagiramaz.
// modul: sys
// beklenen: disallowed effects may be incurred: 1$
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn helper(x: int): int = x

fn bad(x: int):<> int = helper(x)
