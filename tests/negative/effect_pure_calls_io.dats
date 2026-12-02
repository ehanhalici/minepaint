// E01/G21: saf (:<>) cekirdek fonksiyonu LOG_IO kanitini tutsa bile G/C islevini (log_error :<!exn,!ref,!wrt>) cagiramaz.
// modul: sys
// beklenen: disallowed effects may be incurred: \[exn, ref, wrt\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"

fn bad(pf: !LOG_IO | x: int):<> int = let
    val () = log_error(pf | "event=x status=failed")
in
    x
end
