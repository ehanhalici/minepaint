// Gunluk, dosya oldugu sinanmamis stderr tutamacina yazilamaz.
// modul: sys
// beklenen: pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad(logio: !LOG_IO |): void = let
    val h = c_std_handle(logio | STDERR_ID)
    val (pf | _) = c_file_type(logio | h)
    prval Some_p(file) = pf
    var w: uint
    val _ = c_write_file(logio, file | h, "x", 1u, w, the_null_ptr)
in
end
