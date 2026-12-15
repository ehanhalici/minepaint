// T1/G27: dab yelpazesi (DabFan, glColor4f argumanlari) ON-CARPILMIS renk alir (PremulRgba; tek uretici
// canvas/dab_pure.sats premul_of). Duz renk (StraightRgba) yelpazeye konamaz: tile dokusu on-carpilmistir ve duz renk
// GL_ONE, 1 - a karisimiyla yari saydam boyayi yanlis (fazla parlak) birakirdi.
// modul: canvas
// beklenen: The needed term is: S2Etyrec\(flt0; npf=-1; pr=S2Ecst\(float\), pg=S2Ecst\(float\), pb=S2Ecst\(float\), pa=S2Ecst\(float\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/units.sats"
staload "canvas/dab_pure.sats"

fn bad(c: StraightRgba):<> DabFan = @{radius = 1.0f, inner = c, outer = c}
