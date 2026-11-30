#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "draw_engine/brush_view.sats"
staload "sys/capability.sats"
staload "canvas/canvas_view.sats"
staload "ui/ui.sats"
staload "window/window.sats"
staload "app/app.sats"

implement ui_init(argc, argv) = let
    val (bpf | bidx) = minepaint_brush_new()
    val () = minepaint_brush_apply_startup(bpf | bidx)
    val brush = minepaint_brush_stash(bpf | bidx)
    val (cpf | cidx) = canvas_state_create(brush)
    val canvas_state = canvas_stash(cpf | cidx)
    val () = ui_state_new()
    val ret = window_create_and_run(canvas_state)
in
    ret
end
