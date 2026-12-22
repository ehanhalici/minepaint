// G07/G21/G27: odunc alinan GFX_IO sahip disinda sessizce dusurulemez: kanit dogrusal bir view'dur (WIN_IO(1)) ve
// tuketen tek islem window.dats'in yasam dongusu yuzudur (gfx_stop); genel bir "yak" islevi yoktur.
// modul: canvas
// beklenen: linear dynamic variable \[pf\$[0-9]+\(-1\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"

fn drop(pf: GFX_IO | ): void = ()
