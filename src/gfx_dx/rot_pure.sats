// src/gfx_dx/rot_pure.sats
// SAF: derece -> (cos, sin), |deg| < 360 (dab acisi: canvas/dab_pure.sats DabXform). Cift duyarlikli degerden en cok 2^-22
// sapar: tests/windows/gfx_pure_main.c.
fun dx_cos_sin(deg: float):<> @(float, float)
