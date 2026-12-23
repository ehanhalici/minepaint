// Diske indirilmemis (_commit'siz) dosya, kapanmis olsa da COMMITTED kaniti vermez.
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(FILE_SYNCED\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/stdio.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:agz}(fsio: !FS_IO | f: FileP(l, cf_session_tmp, fm_create)): (option_v(COMMITTED(cf_session_tmp), true) | void) = let
    val (pc | c) = c_fclose(fsio | f)
    val () = assertloc(io_ok(c))
    prval Some_p(closed) = pc
in
    (Some_v(COMMIT_OF(closed, closed)) | ())
end
