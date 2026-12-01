// src/draw_engine/helpers.sats
// Motorun saf sayisal yardimcilari (gerceklemesi draw_engine/helpers.dats); C adiyla da disa acik.

// exp(-t / T); T <= 0.001 ise 0 (aninda izleme).
fun engine_exp_decay(T_const: float, t: float): float = "ext#engine_exp_decay"
// a mod N (N = 0 ise 0).
fun engine_mod_arith(a: float, N: float): float = "ext#engine_mod_arith"
// angleB - angleA, (-180, 180] araligina indirgenmis.
fun engine_smallest_angular_difference(
    angleA: float,
    angleB: float
): float = "ext#engine_smallest_angular_difference"
fun engine_hsv_to_rgb(
    h: float,
    s: float,
    v: float
): @(float, float, float) = "ext#engine_hsv_to_rgb"
// RGB <-> 10 bantli spektral gosterim (spektral karistirma icin).
fun rgb_to_spectral(
    r: float,
    g: float,
    b: float,
    spectral: &(@[float][10])
): void = "ext#rgb_to_spectral"
fun spectral_to_rgb(
    spectral: &(@[float][10]),
    rgb: &(@[float][3])
): void = "ext#spectral_to_rgb"
