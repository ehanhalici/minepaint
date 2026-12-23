// G20/G27: tasmasi kanitli `+` (sys/bounded_int.hats) ust siniri bilinmeyen bir sayac uzerinde ilerleyemez: `c + 1`
// icin c < n yetmez, n'in [.., INT_MAX] icinde oldugu tipte olmalidir. Dis sayilar (XI2 aygit/sinif sayisi) bu yuzden
// sinirda CARD16 aralik tipine ayristirilir (win_x11/xi2_pure.sats xi2_card16_try).
// modul: win
// beklenen: unsolved constraint: .*INT_MAX
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

fun count_loop{m:nat}{c:nat | c <= m} .<m-c>. (n: int(m), c: int(c)): void =
    if c < n then count_loop(n, c + 1) else ()
