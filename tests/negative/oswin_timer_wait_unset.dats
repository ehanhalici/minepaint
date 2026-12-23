// Vadesi basariyla kurulmamis zamanlayici beklenemez (sonsuza dek uyurdu): SetWaitableTimer'in sonucu denetlenmeli.
// modul: sys
// beklenen: pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:agz}(clk: !CLOCK_IO | t: !TimerAt(l), due: &DueTime): void = let
    val (pf | _) = c_timer_set(clk | t, due, 0, the_null_ptr, the_null_ptr, 0)
    prval Some_v(armed) = pf
    val _ = c_timer_wait(clk, armed | t, WAIT_FOREVER)
in
end
