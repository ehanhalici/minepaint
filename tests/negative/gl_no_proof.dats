// G21/G27: gl* cagrisi kanitsiz yazilamaz.
// modul: gfx
// beklenen: error\(3\): proof arity mismatch
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "gfx_gl/gl_io.sats"

fn bad(): void = glClear(0)
