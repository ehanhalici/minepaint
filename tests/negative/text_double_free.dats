// G07/G27: Text iki kez serbest birakilamaz (ilk text_free tuketir; eski buf_double_free'nin Text karsiligi: Buf kalkti).
// modul: sys
// beklenen: \[b\$[0-9]+\(-1\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn twice(): void = let
    val b = text_new(256)
    val () = text_free(b)
in
    text_free(b)
end
