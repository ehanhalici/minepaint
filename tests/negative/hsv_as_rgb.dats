// G09 (anlamsal denetim T6, F9): renk degerleri islevler arasinda etiketli kayit olarak gecer (ui.sats Rgb, Hsv). HSV
// uclusunu RGB bekleyen yere vermek (ayni uc float; eski tuple/ayri float yuzunde sessizce derlenirdi: ton kirmizi
// kanal olurdu) etiket uyusmazligidir ve derlenmez.
// modul: ui
// beklenen: cannot be assigned the type \[S2Etyrec\(flt0; npf=-1; r=S2Ecst\(float\), g=
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "ui/ui.sats"
staload "ui/state.sats"

fn hex_of_hsv(c: Hsv): HexVal = hex_of_rgb(c)
