// Genis karaktere ceviri tamponun boyundan buyuk sinirla cagrilamaz.
// modul: sys
// beklenen: unsolved constraint: .*S2Eintinf\(9\)\), S2EVar\([0-9]+->S2Eintinf\(8\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:addr}(fsio: !FS_IO, dst: array_v(wch?, l, 8) | p: ptr(l)): [r:nat] (widen_out(l, 8, r) | int(r)) =
    c_widen(fsio, dst | CODE_UTF8, 0u, "APPDATA", ~1, p, 9)
