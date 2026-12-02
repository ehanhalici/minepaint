// E01/G21: ui'nin saf dosyasi (:<!wrt>, sahne ve yerlesim kumesi) sahnenin imlecini cekip komutu GL'e veremez: cekme
// dongusu (scene_pending/scene_next + GL baglamasi) yalniz kabukta (render_gl.dats, G/C kumesi) yazilabilir.
// modul: ui
// beklenen: disallowed effects may be incurred: \[exn, ref\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
staload "ui/ui.sats"
staload "ui/scene.sats"

fn bad(gio: !GL_IO | sx: float, sy: float, sw: float, u: &UiState):<!wrt> void = let
    var d: SceneData = scene_data_none()
    val c = scene_sidebar_begin(sx, sy, sw, d, u)
in
    if scene_pending(c) then let
        val @(cmd, next) = scene_next(c, d, u)
    in
        glVertex2f(gio | cmd.x0, cmd.y0)
    end
end
