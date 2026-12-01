// src/window/window.sats
// window modulunun acik yuzu: X11 penceresini ve GL baglamini kurup olay dongusunu calistiran program girisi.
staload "canvas/canvas.sats"
staload "sys/log_io.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "ui/ui.sats"

// Surec cikis kodu: 0 = normal kapanis, 1 = pencere/GL kurulamadi (neden log_error ile yazildi). Ortam kanitlari ve
// canvas arenasi kabuktan (app/ui.dats) odunc gelir; X ekrani ve GL baglami bu cagri icinde acilip kapanir.
fun window_create_and_run(
    logio: !LOG_IO, clk: !CLOCK_IO, fsio: !FS_IO | canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    u: &UiState
): [r:nat | r <= 1] int(r) = "ext#window_create_and_run"
