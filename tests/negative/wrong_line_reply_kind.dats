// G22/G27: oturum SATIRI yanitini (Reply(nk_session_line, int(i))) bekleyen satir adimina okuma bitisi turunun yaniti
// verilemez; yuk tipi ayni (int(i)) olsa bile tur indeksi eslesmelidir.
// modul: ui
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(0\); S2Eintinf\(2\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "effect/need.sats"
staload "ui/ui.sats"
staload "ui/session.sats"

fn bad(r: Reply(nk_session_read, int(0)), line: !SessionLine, rb: !RejectBuf, u: &UiState): int =
    session_load_line(r, line, 0, rb, u)
