// G20/G27: sys/bounded_int.hats altinda `+` sonucun [INT_MIN, INT_MAX] icinde oldugunu ister: araligi bilinmeyen
// dogal sayiya 1 eklemek (tasabilir) derlenmez; calisma zamani denetimli prelude islemine dusmez.
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(INT_MAX\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

fn next{n:nat}(n: int(n)): int(n + 1) = n + 1
