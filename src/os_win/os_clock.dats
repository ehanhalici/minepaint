// src/os_win/os_clock.dats
// Saat ve uyku (yuz: sys/clock_io.sats), Windows.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/ret.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

// QueryPerformanceCounter geri gitmez ve saat ayarindan etkilenmez; Windows XP'den beri basarisiz olmaz, sikligi acilista
// sabittir. Iki donus de yine de denetlenir. Siklik her okumada sorulur (ucuz: cekirdek cagrisi degil; global yok).
implement get_time_seconds(clk | ) = let
    var t: TickCount
    var f: TickCount
    val () = t.QuadPart := i2sz(0)
    val () = f.QuadPart := i2sz(0)
    val a = c_perf_frequency(clk | f)
    val b = c_perf_counter(clk | t)
in
    if ret_both(ret_nonzero(a), ret_nonzero(b)) then
        ticks_seconds(t.QuadPart, f.QuadPart)
    else
        @(false, 0.0)
end

implement clock_refused_line() =
    "{\"level\":\"warn\",\"event\":\"clock_read\",\"status\":\"rejected\",\"reason\":\"performance_counter_failed\",\"fallback\":\"time_zero\"}"

// --- Uyku ---
// Yuksek cozunurluklu zamanlayici (Windows 10 1803+): ~0.5 ms adim; olagan Sleep ~15.6 ms adimlidir. true = vade geldi.
fn timer_run{l:agz}{u:nat}(clk: !CLOCK_IO | t: !TimerAt(l), usec: uint(u)):<!exn,!ref,!wrt> bool = let
    var due: DueTime
    val () = due.QuadPart := wait_due(usec)
    val (armed | r) = c_timer_set(clk | t, due, 0, the_null_ptr, the_null_ptr, 0)
in
    if win_true(r) then let
        prval Some_v(pf) = armed
    in
        dword_zero(c_timer_wait(clk, pf | t, WAIT_FOREVER))
    end else let
        prval None_v() = armed
    in
        false
    end
end

// Kapanis hatasi bekleme sonucunu degistirmez, ama yok sayilmaz: uyku o zaman yedek yola duser (yalniz uzar).
fn timer_sleep{u:nat}(clk: !CLOCK_IO | usec: uint(u)):<!exn,!ref,!wrt> bool = let
    val t = c_timer_create(clk | the_null_ptr, the_null_ptr, TIMER_HIGH_RES, TIMER_ACCESS)
in
    if timer_is_open(t) then let
        val waited = timer_run(clk | t, usec)
        val closed = c_timer_close(clk | t)
    in
        ret_both(waited, ret_nonzero(closed))
    end else let
        val () = if c_timer_drop_null(t) then () else ()
    in
        false
    end
end

// Zamanlayici kurulamazsa ya da beklenemezse Sleep: en az istenen sure kadar uyur (wait_ms). Windows'ta sinyal yoktur,
// yani uyku hic yarida kesilmez (SleepInterrupted donmez).
implement sleep_usec(clk | usec) =
    if timer_sleep(clk | usec) then
        SleepFull()
    else let
        val () = c_sleep_ms(clk | wait_ms(usec))
    in
        SleepFull()
    end
