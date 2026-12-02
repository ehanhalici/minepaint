// E01: yerel var'a / yigin dizisine yazan fonksiyon :<> olamaz (wrt etkisi; :<!wrt> gerekir).
// modul: sys
// beklenen: disallowed effects may be incurred: \[wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn bad(x: int):<> int = let
    var acc: int = x
    var tab = @[int][2] (0, 1)
    val () = tab[0] := x
    val () = acc := tab[1]
in
    acc
end
