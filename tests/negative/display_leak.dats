// G07/G27: sahipli X11 Display mp_x_close_display olmadan dusurulemez.
// modul: window
// beklenen: \[d\$[0-9]+\(-1\)\] needs to be consumed but it is preserved with the type \[S2Ecst\(Display\)\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "x11/display_box.sats"

fn leak(d: Display): void = ()
