// E01/G21: canvas'in saf dosyasi (dab_pure tarzi, :<> hesap) `!GL_IO` kaniti tutsa bile GL baglamasini (glColor4f
// :<!exn,!ref,!wrt>) cagiramaz: dab_pure'a GL cizimi eklemek tip hatasidir, cizim kabukta (gfx_gl/gl_store.dats) kalir.
// modul: canvas
// beklenen: disallowed effects may be incurred: \[exn, ref, wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_gl/gl_io.sats"
staload "sys/units.sats"
staload "canvas/dab_pure.sats"

fn bad(gio: !GL_IO | c: PremulRgba):<> void = glColor4f(gio | c.pr, c.pg, c.pb, c.pa)
