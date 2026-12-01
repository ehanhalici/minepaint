// G23/G27: muhurlenmemis TextRaw(n) Text(n) tuketicisine (text_len) verilemez; once text_seal gerekir.
// modul: sys
// beklenen: cannot be assigned the type \[S2Eapp\(S2Ecst\(Text\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn bad{n:pos}(t: !TextRaw(n), n: int(n)): int = text_len(t, n)
