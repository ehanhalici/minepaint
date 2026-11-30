// src/window/window.sats
// window modulunun acik yuzu: X11 penceresini ve GL baglamini kurup olay dongusunu calistiran program girisi.

// Surec cikis kodu: 0 = normal kapanis, 1 = pencere/GL kurulamadi (neden log_error ile yazildi).
fun window_create_and_run(canvas_ptr: int): [r:nat | r <= 1] int(r) = "ext#window_create_and_run"
