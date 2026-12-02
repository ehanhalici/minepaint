// E01/G21: sahnenin islevleri etki tipiyle saftir: `implement` govdesi scene.sats bildiriminin kumesine gore denetlenir,
// yani sahne (scene_pending :<>, scene_next :<!wrt>) G/C kumesindeki hicbir islevi (GL/LOG/FS sarmalayicisi, burada
// G/C kumeli bir kanca) cagiramaz.
// modul: ui
// beklenen: disallowed effects may be incurred: \[exn, ref, wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "ui/ui.sats"
staload "ui/scene.sats"

extern fun scene_io_hook():<!exn,!ref,!wrt> void

implement scene_pending(c) = let
    val () = scene_io_hook()
    val (_ | r) = c
in
    r.p < r.l
end
