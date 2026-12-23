// G07/G27: sahipli XI2 cihaz listesi (DevList) serbest birakilmadan dusurulemez.
// modul: win
// beklenen: \[l\$[0-9]+\(-1\)\] needs to be consumed but it is preserved with the type \[S2Eapp\(S2Ecst\(DevListAt\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "win_x11/devlist.sats"

fn leak(l: DevList): void = ()
