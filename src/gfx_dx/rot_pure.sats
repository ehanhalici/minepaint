// src/gfx_dx/rot_pure.sats
// SAF: derece cinsinden acinin kosinus ve sinusu (GL arka ucunda glRotatef'in isi). Girdi DabXform.angle_deg'dir
// (canvas/dab_pure.sats: sonlu ve (-360, 360) icinde). Ceyrek donuse KESIN indirgeme + polinom; o araliktaki HER float
// girdide MPFR'a karsi tam sayimla hata siniri: tests/gfx_cpu (mutlak hata <= 2^-23). src/gfx_cpu/rot_pure ile AYNI metindir (kapali dizin oradan alinamaz).
fun deg_cos_sin(deg: float):<> @(float, float)
