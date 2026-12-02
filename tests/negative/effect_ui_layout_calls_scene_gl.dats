// E01/G21: ui'nin saf yerlesim dosyasi (layout tarzi, :<!wrt>) sahnenin GL yorumlayicisini (scene_sidebar<GL_IO>:
// sahne sablonlari scene$emit'e bagli oldugundan G/C kumesini tasir) cagiramaz; GL'e inen tek yol render_gl.dats'tir.
// modul: ui
// beklenen: disallowed effects may be incurred: \[exn, ref\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
staload "ui/ui.sats"
staload "ui/layout.sats"
staload "ui/scene.sats"

fn bad(gio: !GL_IO | sx: float, sy: float, sw: float, u: &UiState):<!wrt> void =
    scene_sidebar<GL_IO>(gio | sx, sy, sw, u)
