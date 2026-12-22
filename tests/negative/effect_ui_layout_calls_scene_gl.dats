// E01/G21: ui'nin saf dosyasi (:<!wrt>, sahne ve yerlesim kumesi) sahnenin imlecini cekip komutu cizim katmanina veremez: cekme
// dongusu (scene_pending/scene_next + gfx_ui_cmd) yalniz kabukta (render.dats, G/C kumesi) yazilabilir.
// modul: ui
// beklenen: disallowed effects may be incurred: \[exn, ref\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx/gfx.sats"
staload "ui/ui.sats"
staload "ui/scene.sats"

fn bad(gio: !GFX_IO | sx: float, sy: float, sw: float, u: &UiState, g: !Gfx):<!wrt> void = let
    var d: SceneData = scene_data_none()
    val c = scene_sidebar_begin(sx, sy, sw, d, u)
in
    if scene_pending(c) then let
        val @(cmd, next) = scene_next(c, d, u)
    in
        gfx_ui_cmd(gio | cmd, g)
    end
end
