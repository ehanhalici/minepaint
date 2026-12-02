// E01/G21: saf adim (window/step_pure) etki tipiyle saftir: `implement` govdesi step_pure.sats bildiriminin kumesine gore
// denetlenir; X/GL/LOG kanitli bir G/C kumeli islev (burada bir kanca) saf adimdan cagrilamaz.
// modul: window
// beklenen: disallowed effects may be incurred: \[exn, ref, wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "window/step_pure.sats"

extern fun step_io_hook():<!exn,!ref,!wrt> void

implement app_continues(m) = let
    val () = step_io_hook()
in
    true
end
