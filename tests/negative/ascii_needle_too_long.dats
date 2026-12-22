// sys/ascii_ci.sats: aranan dizgenin uzunlugu tipte <= ASCII_NEEDLE_MAX (64). 65 karakterlik aranan derlenmez.
// modul: sys
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/ascii_ci.sats"

fn bad(h: string):<> bool = str_has_ci(h, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
