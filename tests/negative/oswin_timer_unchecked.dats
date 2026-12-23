// Kurulamamis olabilecek (NULL) zamanlayici denetlenmeden kapatilamaz.
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(>\); .*S2Ecst\(null\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad(clk: !CLOCK_IO |): void = let
    val t = c_timer_create(clk | the_null_ptr, the_null_ptr, TIMER_HIGH_RES, TIMER_ACCESS)
    val _ = c_timer_close(clk | t)
in
end
