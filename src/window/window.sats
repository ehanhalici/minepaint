// src/window/window.sats
// window modulunun acik yuzu: X11 penceresini ve GL baglamini kurup olay dongusunu calistiran program girisi.
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "sys/log_io.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/mem_io.sats"
staload "ui/ui.sats"

// Surec cikis kodu: 0 = normal kapanis, 1 = pencere/GL kurulamadi (neden log_error ile yazildi). Ortam kanitlari ve
// canvas arenasi cagri boyunca bu modulun dunya kutusuna (window/events.dats World) devredilir ve donuste geri verilir
// (kabuk app/ui.dats onlari birakir). Arayuz durumu burada tuketilir: oturum kaydindan sonra (pencere acilamazsa hemen)
// birakilir; degerle geri donmez (T008 Debug yigini: her donus cercevesinde bir kopya). X ekrani ve GL baglami bu cagri
// icinde acilip kapanir.
vtypedef WindowRun(n:int,nb:int) = [r:nat | r <= 1] @(int(r), CanvasArena(n, nb))

fun window_create_and_run{c,n,nb:nat | c < n}(
    logio: LOG_IO, clk: CLOCK_IO, fsio: FS_IO, mio: MEM_IO | canvas: CanvasId(c),
    ca: CanvasArena(n, nb),
    u: UiState
):<!ntm,!exn,!ref,!wrt>(LOG_IO, CLOCK_IO, FS_IO, MEM_IO | WindowRun(n, nb)) = "ext#window_create_and_run"
