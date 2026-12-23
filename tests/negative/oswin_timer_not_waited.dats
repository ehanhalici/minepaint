// Kurulan zamanlayici beklenmeden birakilamaz.
// modul: sys
// beklenen: \[armed\$[0-9]+\(-1\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:agz}(clk: !CLOCK_IO, armed: TIMER_DUE(l) | t: TimerAt(l)): int = c_timer_close(clk | t)
