// Dizide bir komutluk yer kalmadan komut islenemez: once cizilip bosaltilir.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx/draw_cmd.sats"
staload "gfx_dx/vert_pure.sats"

fn bad(p: &UiPen, vs: !Verts, c: DrawCmd):<!wrt> bool = let
    val s = tri_cmd(p, vs, BATCH_N, c)
in
    s.draw
end
