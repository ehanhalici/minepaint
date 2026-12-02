// src/app/app.sats
// Uygulama kabugu: firca, canvas ve arayuz durumunu kurup pencereyi calistirir (main.dats cagirir).

// Donus window_create_and_run cikis kodudur: 0 = normal kapanis, 1 = pencere/GL kurulamadi.
fun ui_init{n:int}(
    argc: int(n),
    argv: !argv(n)
):<!ntm,!exn,!ref,!wrt> [r:nat | r <= 1] int(r) = "ext#ui_init"
