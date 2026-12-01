// G07/G27: sahipli MpApp app_destroy olmadan dusurulemez.
// modul: window
// beklenen: \[app\$[0-9]+\(-1\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "window/app_box.sats"

fn leak(app: MpApp): void = ()
