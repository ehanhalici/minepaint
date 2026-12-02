// E01: firca motorunun durum guncelleyen API'si (:<!wrt>, rng_double_next) saf (:<>) fonksiyondan cagrilamaz.
// modul: draw_engine
// beklenen: disallowed effects may be incurred: \[wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "draw_engine/rng.sats"

fn bad(h: RngH, rs: &RngArena):<> double = rng_double_next(h, rs)
