// G09 (anlamsal denetim T6, F8/S8): arayuz girisleri yalniz MANTIKSAL konum alir (ui.sats LogLocal / LogPos /
// LogExtent; ureticileri window/step_pure.dats olcek donusturuculeri). X olayinin FIZIKSEL konumunu (ScreenPos) olcek
// donusumu olmadan arayuze vermek -- q = 8'de tiklama iki kat uzaga duser -- tip uyusmazligidir ve derlenmez.
// modul: ui
// beklenen: cannot be assigned the type \[S2Etyrec\(flt0; npf=-1; lpos=
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/screen_px.sats"
staload "ui/ui.sats"

fn hover_phys(x: ScreenPos, y: ScreenPos, w: LogExtent, t: double, u: &UiState): void =
    widgets_on_edge_hover(x, @{lpos = y}, w, t, u)
