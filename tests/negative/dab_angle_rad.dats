// T1/G27: motorun dab acisi DERECEDIR (Dab.angle: Deg, sys/units.sats). Ciplak float (eskiden radyan sanilan deger;
// derece/radyan hatasi aralik ispatlarindan geciyordu) Dab.angle alanina verilemez: alan etiketli kayittir.
// modul: draw_engine
// beklenen: The needed term is: S2Etyrec\(flt0; npf=-1; deg=S2Ecst\(float\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/units.sats"
staload "draw_engine/brush_view.sats"

fn bad(rad: float):<> Dab = @{
    x = 0.0f,
    y = 0.0f,
    radius = @{wpx = 2.0f},
    rgb = @{sr = 0.0f, sg = 0.0f, sb = 0.0f},
    opaque = 1.0f,
    hardness = 1.0f,
    aspect = 1.0f,
    angle = rad,
    extent = DabFinite()
}
