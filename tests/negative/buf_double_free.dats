// G07/G27: Buf iki kez serbest birakilamaz (ilk buf_free tuketir).
// modul: sys
// beklenen: \[b\$[0-9]+\(-1\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn twice(): void = let
    val b = buf_new{KIND_XEV}(256)
    val () = buf_free(b)
in
    buf_free(b)
end
