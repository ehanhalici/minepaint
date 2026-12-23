#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "app/app.sats"

// Dynload runs each unit's top-level initialisers. No unit allocates at top level any more (G25): arenas,
// tables and UI/input state are linear values created in app/ui.dats and freed at shutdown. The paths must
// match patsopt -d. Backend directories (gfx_*, win_*, surf_*) are never listed: their initialisers are empty.
#dynload "src/draw_engine/setting_id.dats"
#dynload "src/draw_engine/state_id.dats"
#dynload "src/draw_engine/input_id.dats"
#dynload "src/ui/slider_id.dats"
#dynload "src/draw_engine/color.dats"
#dynload "src/draw_engine/mapping.dats"
#dynload "src/draw_engine/brush_settings.dats"
#dynload "src/draw_engine/rng.dats"
#dynload "src/draw_engine/brush.dats"
#dynload "src/canvas/layer.dats"
#dynload "src/canvas/stroke_queue.dats"
#dynload "src/canvas/canvas.dats"
#dynload "src/ui/state.dats"
#dynload "src/window/input.dats"
#dynload "src/brushes/catalog.dats"
#dynload "src/brushes/classic.dats"
#dynload "src/brushes/deevad.dats"
#dynload "src/brushes/dieterle.dats"
#dynload "src/brushes/experimental.dats"
#dynload "src/brushes/ramon.dats"
#dynload "src/brushes/tanda.dats"
#dynload "src/brushes/kaerhon.dats"

// Surec cikis kodu ui_init'ten gelir: 0 = normal kapanis, 1 = pencere/GL kurulamadi (neden loglandi).
implement main(argc, argv) = ui_init(argc, argv)
