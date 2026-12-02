// G09/G27: Text(n) kapasitesi tipte: n baytlik tamponda indeks n okunamaz (okunabilen son indeks n-2; n-1 tipte 0).
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(<\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn bad(): char = let
    val t = text_new(16)
    val c = text_at(t, 16)
    val () = text_free(t)
in
    c
end
