// src/os_posix/os_clock.dats
// Saat ve uyku (yuz: sys/clock_io.sats), POSIX.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/ret.sats"
staload "os_posix/posix.sats"
staload "os_posix/os_pure.sats"

// CLOCK_MONOTONIC geri gitmez ve saat ayarindan (NTP, elle) etkilenmez. clock_gettime basarida 0, hatada -1 doner
// (yalniz gecersiz saat kimligi ya da isaretci; burada sabit CLOCK_MONOTONIC ve yigin degiskeni, yani pratikte hic).
implement get_time_seconds(clk | ) = let
    var ts: mp_timespec
    val () = ts.tv_sec := 0L
    val () = ts.tv_nsec := 0L
    val r = c_clock_gettime(clk | CLOCK_MONOTONIC, ts)
in
    if ret_zero(r) then
        @(true, timespec_seconds(ts.tv_sec, ts.tv_nsec))
    else
        @(false, 0.0)
end

implement clock_refused_line() =
    "{\"level\":\"warn\",\"event\":\"clock_read\",\"status\":\"rejected\",\"reason\":\"clock_gettime_failed\",\"fallback\":\"time_zero\"}"

// tv_nsec = (usec mod 1e6) * 1000 < 1e9 her zaman kurulur (os_pure), yani EINVAL yoktur; tek hata yolu sinyalle erken
// uyanmadir (EINTR, -1).
implement sleep_usec(clk | usec) = let
    var ts: mp_timespec
    val () = ts.tv_sec := usec_to_sec(usec)
    val () = ts.tv_nsec := usec_to_nsec(usec)
in
    if ret_zero(c_nanosleep(clk | ts, the_null_ptr)) then
        SleepFull()
    else
        SleepInterrupted()
end
