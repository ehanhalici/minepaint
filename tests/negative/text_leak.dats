// G07/G27: sahipli Text serbest birakilmadan dusurulemez (eski buf_leak'in Text karsiligi: Buf kalkti).
// modul: sys
// beklenen: \[b\$[0-9]+\(-1\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn leak(): void = let
    val b = text_new(256)
in
    ()
end
