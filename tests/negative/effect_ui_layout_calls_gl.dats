// E01/G21: ui'nin saf dosyasi (:<>) `!GL_IO` tutan herhangi bir islevi cagiramaz: ne GL baglamasini (glClear) ne de
// ui.sats'in cizim girislerini (widgets_render, kabuk render.dats'tadir).
// modul: ui
// beklenen: disallowed effects may be incurred: \[exn, ref, wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_gl/gl_io.sats"
staload "gfx/gfx.sats"
staload "ui/ui.sats"
staload "ui/layout.sats"

fn bad_gl(gio: !GL_IO | ):<> void = glClear(gio | 0)

fn bad_render(gio: !GFX_IO | sx: float, sy: float, sw: float, sh: int, u: &UiState, g: !Gfx):<> void =
    widgets_render(gio | sx, sy, sw, sh, u, g)
