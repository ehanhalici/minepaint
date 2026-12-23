// Zamanlayici iki kez kapatilamaz.
// modul: sys
// beklenen: \[t\$[0-9]+\(-1\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:agz}(clk: !CLOCK_IO | t: TimerAt(l)): void = let
    val _ = c_timer_close(clk | t)
    val _ = c_timer_close(clk | t)
in
end
