// E01/G21: `:<!wrt>` (saf dosyada izinli en genis kume) da GL baglamasini cagiramaz: yalniz exn/ref eksik kalir.
// modul: canvas
// beklenen: disallowed effects may be incurred: \[exn, ref\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_gl/gl_io.sats"
staload "sys/units.sats"
staload "canvas/dab_pure.sats"

fn bad(gio: !GL_IO | c: PremulRgba, out: &float):<!wrt> void = let
    val () = out := c.pr
in
    glColor4f(gio | c.pr, c.pg, c.pb, c.pa)
end
