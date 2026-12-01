// G07/G27: sahipli GLX baglami (GlCtx) glXDestroyContext olmadan dusurulemez.
// modul: window
// beklenen: \[c\$[0-9]+\(-1\)\] needs to be consumed but it is preserved with the type \[S2Ecst\(GlCtx\)\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "gl/glctx_box.sats"

fn leak(c: GlCtx): void = ()
