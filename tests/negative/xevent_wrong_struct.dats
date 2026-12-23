// G09/G23/G27: X yapilari ayri C tipleridir (win_x11/event.sats $extype_struct): XSizeHints, XEvent bekleyen yere (XNextEvent
// hedefi) verilemez (eski buf_wrong_kind'in karsiligi: tur etiketli Buf kalkti, tur artik C yapisinin kendisidir).
// modul: win
// beklenen: tyreckind mismatch: fltext\(XSizeHints\) <> fltext\(XEvent\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "win_x11/event.sats"

extern fun need_event(e: &XEvent? >> XEvent): void

fn bad(): void = let
    var h: XSizeHints
    val () = need_event(h)
in
    ()
end
