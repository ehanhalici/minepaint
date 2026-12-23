// G22/G27: kuyruga bakis yanitini (Reply(nk_peek, PeekInfo)) bekleyen bosluk otomatik tekrari kararina bekleyen sayi
// yaniti verilemez; yuk tipi ayni (PeekInfo) olsa bile tur indeksi eslesmelidir.
// modul: window
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(3\); S2Eintinf\(5\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "effect/need.sats"
staload "win/win_event_pure.sats"
staload "window/step_pure.sats"

fn bad(m: &AppModel, t: ulint, r: Reply(nk_pending, PeekInfo)): PeekOutcome = app_on_peek(m, t, r)
