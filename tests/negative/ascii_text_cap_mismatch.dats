// sys/ascii_ci.sats text_has_ci: kapasite tampondan gelir. 128 baytlik tampona 129 kapasitesi verilemez (okuma tampon
// disina tasardi).
// modul: sys
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/ascii_ci.sats"

fn bad(b: !Text(128)):<> bool = text_has_ci(b, 129, "pressure")
