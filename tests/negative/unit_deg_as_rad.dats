// T0/G27 (birim sozlugu pilotu, sys/units.sats): etiketli duz kayit tipi anlami tasir. Derece bekleyen yere radyan
// etiketli kayit (`@{rad = ..}`) verilemez: ATS2 kayit etiketlerini birlestirir, etiket uyusmazligi tip hatasidir.
// Bugunku derece/radyan hatasi (aci radyan sanildi) aralik tipiyle (-360, 360) yakalanmamisti.
// modul: sys
// beklenen: The needed term is: S2Etyrec\(flt0; npf=-1; deg=S2Ecst\(float\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/units.sats"

fn turn(a: Deg):<> float = a.deg

fn bad():<> float = turn(@{rad = 1.5707964f})
