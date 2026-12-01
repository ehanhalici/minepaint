// G09/G27: Buf(k, n) kapasitesi tipte: 128 baytlik tampon 256 bayt isteyen XEvBuf yerine gecemez.
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(128\); S2Eintinf\(256\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn need_xev(b: !XEvBuf): void = ()

fn bad(): void = let
    val b = buf_new{KIND_XEV}(128)
    val () = need_xev(b)
in
    buf_free(b)
end
