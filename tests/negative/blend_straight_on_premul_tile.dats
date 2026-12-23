// T2/G27: tile dokusu ON-CARPILMIS renk tutar (canvas/layer_box.sats TILE_ENC = ENC_PREMUL). Tile'lari pencereye
// birlestirme denklemi tile kodlamasindan okumalidir (BlendEq(TILE_ENC, d)); duz alfa denklemi (BlendStraightOnto:
// GL_SRC_ALPHA, 1 - src_a) rengi ikinci kez a ile carpip yari saydam boyayi koyulastiriyordu (ac82a8d oncesi hata).
// Bu karisim artik derlenmez.
// modul: canvas
// beklenen: unsolved constraint: C3NSTRprop\(C3TKmain\(\); S2Eeqeq\(S2Eintinf\(1\); S2Eintinf\(0\)\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "sys/units.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/canvas_id.sats"
staload "canvas/layer_view.sats"

fn bad{l:nat | l < LAYER_CAP}(
    gio: !GFX_IO | c: CanvasId(l),
    view: ViewRect,
    v: CanvasView,
    la: !LayerArena,
    g: !Gfx
):<!exn,!ref,!wrt> void = layer_draw_tiles(gio | BlendStraightOnto(), c, view, v, la, g)
