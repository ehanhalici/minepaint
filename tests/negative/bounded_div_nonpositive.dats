// G20/G27: sys/bounded_int.hats altinda bolen pozitif olmali: isareti bilinmeyen bolen (sifira bolme, INT_MIN / -1)
// derlenmez.
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(>\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

fn ratio{i:nat}{j:int}(x: int(i), y: int(j)): int = x / y
