// Metnin boyundan cok bayt yazdirilamaz.
// modul: sys
// beklenen: unsolved constraint: .*S2Eintinf\(3\)\), S2EVar\([0-9]+->S2Eint\(2\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:addr}(logio: !LOG_IO, file: STDERR_FILE(l) | h: ptr(l)): void = let
    var w: uint
    val _ = c_write_file(logio, file | h, "ab", 3u, w, the_null_ptr)
in
end
