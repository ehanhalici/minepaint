#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "draw_engine/brush_view.sats"
staload "sys/effect_root.sats"
staload "sys/log_io.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/mem_io.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"
staload "ui/ui.sats"
staload "window/window.sats"
staload "app/app.sats"

// Pencere ve olay dongusu: ortam kanitlari ve canvas arenasi cagri boyunca devredilir, geri alinir; arayuz durumu pencere
// modulunde tuketilir.
fn run_window{c,n,nb:nat | c < n}(
    logio: LOG_IO, clk: CLOCK_IO, fsio: FS_IO, mio: MEM_IO | canvas: CanvasId(c),
    ca: CanvasArena(n, nb)
):<!ntm,!exn,!ref,!wrt> [r:nat | r <= 1] int(r) = let
    val (logio1, clk1, fsio1, mio1 | @(ret, ca1)) =
        window_create_and_run(logio, clk, fsio, mio | canvas, ca, ui_state_new())
    val () = canvas_arena_free(ca1)
    val () = env_close(logio1, clk1, fsio1, mio1 |)
in
    ret
end

// Surec omurlu durumun tek sahibi (G25): ortam kanitlari, firca arenasi (canvas arenasina devredilir) ve canvas
// arenasi burada kurulur ve normal kapanista (pencere acilamasa da) ters sirada serbest birakilir. env_close'tan
// sonra ATS yiginda canli blok kalmaz (LeakSanitizer cikis taramasi bunu sinar). Tek firca bos firca arenasinda,
// tek canvas bos canvas arenasinda olusturulur: kapasiteler (0 < BRUSH_CAP, 0 < CANVAS_CAP) ve tutamaclarin
// gecerliligi (firca 0 < 1, canvas 0 < 1) STATIK olgudur; ret yolu ve calisma zamani denetimi yoktur.
implement ui_init(argc, argv) = let
    val (logio, clk, fsio, mio | ()) = env_open()
    val ba = brush_arena_new()
    val brush = minepaint_brush_new(ba)
    val () = minepaint_brush_apply_startup(brush, ba)
    val ca = canvas_arena_new(ba)
    val canvas = canvas_create(brush, ca)
in
    run_window(logio, clk, fsio, mio | canvas, ca)
end
