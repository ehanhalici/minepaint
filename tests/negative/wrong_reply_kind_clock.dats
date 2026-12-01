// G22/G27: saat yanitini (Reply(nk_clock, double)) bekleyen kare planina baska turun yaniti verilemez; yuk tipi ayni
// (double) olsa bile tur indeksi eslesmelidir (olay dongusunun duz yanitlari, effect/need.sats).
// modul: window
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(4\); S2Eintinf\(6\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "effect/need.sats"
staload "ui/ui.sats"
staload "window/step_pure.sats"

fn bad(m: &AppModel, r: Reply(nk_xevent, double), u: &UiState): FramePlan = app_frame_plan(m, r, u)
