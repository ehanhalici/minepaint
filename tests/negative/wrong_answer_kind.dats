// G22/G27: oturum OKUMA yanitini bekleyen erisiciye YAZMA yaniti verilemez (Need(k)/Answer(k) turu eslesmeli).
// modul: effect
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(1\); S2Eintinf\(0\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "effect/need.sats"

fn bad(a: Answer(nk_session_write)): SessionRead = answer_session_read(a)
