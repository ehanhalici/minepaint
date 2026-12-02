// src/draw_engine/helpers.sats
// Motorun saf sayisal yardimcilari (gerceklemesi draw_engine/helpers.dats); C adiyla da disa acik.

// exp(-t / T); T <= 0.001 ise 0 (aninda izleme).
fun engine_exp_decay(T_const: float, t: float):<> float = "ext#engine_exp_decay"
fun engine_hsv_to_rgb(
    h: float,
    s: float,
    v: float
):<> @(float, float, float) = "ext#engine_hsv_to_rgb"
