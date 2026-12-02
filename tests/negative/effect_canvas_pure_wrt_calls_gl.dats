// E01/G21: `:<!wrt>` (saf dosyada izinli en genis kume) da GL baglamasini cagiramaz: yalniz exn/ref eksik kalir.
// modul: canvas
// beklenen: disallowed effects may be incurred: \[exn, ref\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
staload "canvas/dab_pure.sats"

fn bad(gio: !GL_IO | c: Rgba, out: &float):<!wrt> void = let
    val () = out := c.r
in
    glColor4f(gio | c.r, c.g, c.b, c.a)
end
