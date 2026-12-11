// G20/G27: taban bolmesi (bounded_fdiv64) tipte INT_MIN..INT_MAX ister ve sonucu 64 * q <= x < 64 * q + 64 ile belirler:
// sonuc, sifira dogru kesen (x / 64) dogal bolme diye kullanilamaz (negatif x'te farkli).
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(<=\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

fn bad{i:int | INT_MIN <= i; i <= INT_MAX}(x: int(i)):<> natLte(1000000000) = bounded_fdiv64(x)
