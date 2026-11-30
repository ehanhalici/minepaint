// src/ui/color.sats
// Renk uzayi donusumleri (HSV <-> RGB, 0..1 araliginda); gerceklemesi ui/color.dats.

fun hsv_to_rgb(h: float, s: float, v: float): @(float, float, float) = "ext#hsv_to_rgb"
fun rgb_to_hsv(r: float, g: float, b: float): @(float, float, float) = "ext#rgb_to_hsv"
