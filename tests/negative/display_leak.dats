// G07/G27: sahipli X11 Display (assume'suz DisplayAt(l)) XCloseDisplay olmadan dusurulemez.
// modul: window
// beklenen: \[d\$[0-9]+\(-1\)\] needs to be consumed but it is preserved with the type \[S2Eapp\(S2Ecst\(DisplayAt\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "win_x11/display_box.sats"

fn leak(d: Display): void = ()
