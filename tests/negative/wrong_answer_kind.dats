// G22/G27: oturum OKUMA bitisini (Reply(nk_session_read, LoadReply)) bekleyen cekirdege YAZMA yaniti verilemez; yuk
// tipi ayni (LoadReply) olsa bile tur indeksi eslesmelidir (oturumun duz yanitlari, effect/need.sats).
// modul: ui
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(1\); S2Eintinf\(0\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "effect/need.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"

fn bad{n,nb:int}(
    r: Reply(nk_session_write, LoadReply),
    c: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
): LoadOutcome = session_load_finish(r, c, ca, u)
