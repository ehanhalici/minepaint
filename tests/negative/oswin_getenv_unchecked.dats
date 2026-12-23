// GetEnvironmentVariableW'nun sonucu denetlenmeden (sigmayan ya da olmayan degisken) yol olarak kullanilamaz.
// modul: sys
// beklenen: pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l,q:addr}(
    fsio: !FS_IO, name: !wide_v(q, 7, 8), dst: array_v(wch?, l, 260) | nm: ptr(q), p: ptr(l)
): (array_v(wch?, l, 260) | void) = let
    val (pf | _) = c_getenv_wide(fsio, name, dst | nm, p, 260u)
    prval ENV_FOUND(w) = pf
in
    (wide_drop(w) | ())
end
