// Bir dosyanin taniticisiyla baska dosya diske indirilmis sayilamaz.
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Evar\(q\([0-9]+\)\); S2Evar\(l\([0-9]+\)\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/stdio.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l,q:agz}(
    fsio: !FS_IO, flushed: FLUSHED(l, cf_session_tmp) | f: !FileP(l, cf_session_tmp, fm_create), g: !FileP(q, cf_session, fm_read)
): void = let
    val (of_file | d) = c_fileno(fsio | g)
    val (ps | r) = c_commit(fsio, flushed, of_file | d)
in
end
