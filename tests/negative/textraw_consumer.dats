// G23/G27: muhurlenmemis TextRaw(n) Text(n) tuketicisine (text_len) verilemez; once text_seal gerekir (TextRaw n baytlik
// array_v tasir, Text ise text_v: ilk n-1 bayt + `char(0) @` son bayt; gorunumler farkli).
// modul: sys
// beklenen: cannot be assigned the type \[S2Etyrec.*S2Ecst\(text_v\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn bad{n:pos}(t: !TextRaw(n), n: int(n)): int = text_len(t, n)
