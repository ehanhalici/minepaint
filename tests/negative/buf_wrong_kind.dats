// G09/G23/G27: Buf turu tipte: SwaBuf (KIND_SWA = 2) HintsBuf (KIND_HINTS = 3) bekleyen yere verilemez.
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(2\); S2Eintinf\(3\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn need_hints(b: !HintsBuf): void = ()

fn bad(): void = let
    val b = buf_new{KIND_SWA}(256)
    val () = need_hints(b)
in
    buf_free(b)
end
