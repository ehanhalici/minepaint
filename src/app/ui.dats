#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "draw_engine/brush_view.sats"
staload "sys/capability.sats"
staload "sys/effect_root.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"
staload "ui/ui.sats"
staload "window/window.sats"
staload "app/app.sats"

// Surec omurlu durumun tek sahibi (G25): ortam kanitlari, firca arenasi (canvas arenasina devredilir) ve canvas
// arenasi burada kurulur ve normal kapanista (pencere acilamasa da) ters sirada serbest birakilir. env_close canli
// blok raporunu (MINEPAINT_MEMCHECK) yazar; o noktada ATS yiginda canli blok kalmaz.
implement ui_init(argc, argv) = let
    val (logio, clk, fsio | ()) = env_open()
    val ba = brush_arena_new()
    val (bpf | bidx) = minepaint_brush_new(ba)
    val () = minepaint_brush_apply_startup(bpf | bidx, ba)
    val brush = minepaint_brush_stash(bpf | bidx, ba)
    val ca = canvas_arena_new(ba)
    val (cpf | cidx) = canvas_state_create(brush, ca)
    val canvas_state = canvas_stash(cpf | cidx, ca)
    var u: UiState = ui_state_new()
    val ret = window_create_and_run(logio, clk, fsio | canvas_state, ca, u)
    val () = ui_state_free(u)
    val () = canvas_arena_free(ca)
    val () = env_close(logio, clk, fsio |)
in
    ret
end
