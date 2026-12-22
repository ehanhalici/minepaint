// G07/G27: cizim ara katmaninin durumu (Gfx: tile pikselleri, geri al havuzu) gfx_free olmadan dusurulemez.
// modul: gfx
// beklenen: linear dynamic variable \[g\$[0-9]+\(-1\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx/gfx.sats"

fn leak(): void = let
    val g = gfx_new()
in
    ()
end
