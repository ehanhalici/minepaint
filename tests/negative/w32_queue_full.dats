// Yeri sinanmamis kuyruga ileti islenemez: olay dusmez, ileti Windows'ta bekler.
// modul: win_win32
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "win_win32/w32_pure.sats"

fn bad{h:nat}{n:qix | h <= n}(r: &W32Rec(h, n) >> W32Rec(h, n2), o: Look):<!wrt> #[n2:int | n <= n2] void = w32_look(r, o)
