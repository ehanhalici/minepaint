// G07/G23/G27: text_free ile tuketilmis Text(n) yeniden okunamaz (serbest birakma sonrasi kullanim).
// modul: sys
// beklenen: \[t\$[0-9]+\(-1\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"

fn bad(): char = let
    val t = text_new(16)
    val () = text_free(t)
in
    text_at(t, 0)
end
