// _commit, C tamponu bosaltilmadan (fflush basarisi olmadan) cagrilamaz: yarim dosya diske inmis sayilirdi.
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(FLUSHED\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/stdio.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:agz}(fsio: !FS_IO | f: !FileP(l, cf_session_tmp, fm_create)): void = let
    val (pf | _) = c_fflush(fsio | f)
    val (of_file | d) = c_fileno(fsio | f)
    val (_ | _) = c_commit(fsio, pf, of_file | d)
in
end
