// G22/G27: bekleyen olay sayisi yanitini (Reply(nk_pending, PendingCount)) bekleyen bosaltma planina saat yaniti
// verilemez; yuk tipi ayni (PendingCount) olsa bile tur indeksi eslesmelidir.
// modul: window
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(6\); S2Eintinf\(3\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "effect/need.sats"
staload "win/win_event_pure.sats"
staload "window/step_pure.sats"

fn bad(r: Reply(nk_clock, PendingCount)): DrainPlan = app_drain_plan(r)
