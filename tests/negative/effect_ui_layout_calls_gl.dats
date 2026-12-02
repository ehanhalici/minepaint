// E01/G21: ui'nin saf dosyasi (:<>) `!GL_IO` tutan herhangi bir islevi cagiramaz: ne GL baglamasini (glClear) ne de
// ui.sats'in GL girislerini (widgets_render, kabuk render_gl.dats'tadir).
// modul: ui
// beklenen: disallowed effects may be incurred: \[exn, ref, wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
staload "ui/ui.sats"
staload "ui/layout.sats"

fn bad_gl(gio: !GL_IO | ):<> void = glClear(gio | 0)

fn bad_render(gio: !GL_IO | sx: float, sy: float, sw: float, sh: int, u: &UiState):<> void =
    widgets_render(gio | sx, sy, sw, sh, u)
