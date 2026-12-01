// G09/G27: satir retleri tamponu sabit boyludur (session_read_max = 4096): tavandaki indekse yazmak derlenmez; satir
// adimi da ret sayisinin satir indeksini asmadigini (n <= i < 4096) ister.
// modul: effect
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "effect/need.sats"

fn bad(rb: !RejectBuf): void = reject_buf_set(rb, 4096, RejectUnknownLine())
