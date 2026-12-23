// G07/G27: sahipli GLX baglami (GlCtx) glXDestroyContext olmadan dusurulemez.
// modul: window
// beklenen: \[c\$[0-9]+\(-1\)\] needs to be consumed but it is preserved with the type \[S2Eapp\(S2Ecst\(GlCtxAt\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "surf_gl_x11/glctx_box.sats"

fn leak(c: GlCtx): void = ()
