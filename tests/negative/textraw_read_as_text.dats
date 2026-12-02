// G23/G27: muhurlenmemis TextRaw(n) (C yazicisinin n baytlik dizisi, NUL garantisi yok) Text(n) gibi okunamaz: text_at
// muhurlu metnin gorunumunu (ilk n-1 bayt + `char(0) @` son bayt) ister; once text_seal gerekir.
// modul: sys
// beklenen: cannot be assigned the type \[S2Etyrec.*S2Ecst\(text_v\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"

fn bad{n:int | n >= 2}(t: !TextRaw(n)): char = text_at(t, 0)
