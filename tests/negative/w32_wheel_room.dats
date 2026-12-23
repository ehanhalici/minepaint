// Tekerlege ayrilan yer butun centiklere yetmelidir (en cok 274 centik, 548 olay).
// modul: win_win32
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/msg_pure.sats"
staload "win_win32/w32_pure.sats"

fn bad{h:nat}{n:qix | h <= n; n + 500 <= EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2), w: Words, o: Origin, ms: Word32):<!wrt>
    #[n2:int | n <= n2] void = w32_wheel(r, w, o, ms)
