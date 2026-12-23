// Sleep'e INFINITE verilemez.
// modul: sys
// beklenen: unsolved constraint: .*S2Eintinf\(4294967295\)\), S2Ecst\(UINT_TOP\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad(clk: !CLOCK_IO |): void = c_sleep_ms(clk | 4294967295u)
