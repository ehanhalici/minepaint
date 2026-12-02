// G09/G27: Text(n) kapasitesi tipte: 128 baytlik metin 256 bayt isteyen yere gecemez (eski buf_capacity'nin Text
// karsiligi: Buf kalkti; kapasite etiketi text_cap(n) tuplenin ilk bilesenidir).
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(128\); S2Eintinf\(256\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn need_256(b: !Text(256)): void = ()

fn bad(): void = let
    val b = text_new(128)
    val () = need_256(b)
in
    text_free(b)
end
