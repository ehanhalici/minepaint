// G07/G27: sahipli File file_close olmadan dusurulemez.
// modul: sys
// beklenen: \[f\$[0-9]+\(-1\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/fs_io.sats"

fn leak(f: File): void = ()
