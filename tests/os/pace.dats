// tests/os/pace.dats
// modul: sys
// Saat ve uyku sinamasi (yalniz sys/ yuzleri): her uyku istenen sureden kisa degildir (arka ucun kendi saatiyle), saat
// art arda okumalarda geri gitmez. Saat reddedilirse nedenini loglar. stdout'un son satiri gecen sure (us), betik onu
// disaridan olcer. stderr: yalniz gunluk.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/clock_io.sats"
staload "sys/log_io.sats"
staload "sys/effect_root.sats"

fun forward{n:nat | n <= 100000} .<n>. (clk: !CLOCK_IO | n: int(n), last: double): bool =
    if n > 0 then let
        val @(ok, t) = get_time_seconds(clk |)
    in
        if ok && t >= last then forward(clk | n - 1, t) else false
    end else
        true

fun naps{n:nat | n <= 100000} .<n>. (clk: !CLOCK_IO | n: int(n), usec: [u:nat] uint(u), want: double): bool =
    if n > 0 then let
        val @(a, t0) = get_time_seconds(clk |)
        val fate = sleep_usec(clk | usec)
        val full = (case+ fate of SleepFull() => true | SleepInterrupted() => false): bool
        val @(b, t1) = get_time_seconds(clk |)
    in
        if a && b && full && t1 - t0 >= want then naps(clk | n - 1, usec, want) else false
    end else
        true

fn check(ok: bool, what: string): bool = ((if ok then println!("ok   ", what) else println!("FAIL ", what)); ok)

implement main0() = let
    val (logio, clk, fsio, mio | ()) = env_open()
    val @(ok, t0) = get_time_seconds(clk |)
    val pass = (
        if ok then let
            val a = check(forward(clk | 100000, t0), "100000 okuma geri gitmez")
            val b = check(naps(clk | 20, 0u, 0.0), "0 us")
            val c = check(naps(clk | 20, 1u, 0.000001), "1 us")
            val d = check(naps(clk | 20, 999u, 0.000999), "999 us")
            val e = check(naps(clk | 20, 1001u, 0.001001), "1001 us")
            val f = check(naps(clk | 20, 10000u, 0.01), "10000 us (kare arasi)")
            val g = check(naps(clk | 4, 15626u, 0.015626), "15626 us")
        in
            a && b && c && d && e && f && g
        end else let
            val () = log_error(logio | clock_refused_line())
        in
            check(false, "saat okunur")
        end
    ): bool
    val @(_, t1) = get_time_seconds(clk |)
    val () = println!("us ", g0float2int_double_int((t1 - t0) * 1000000.0))
    val () = env_close(logio, clk, fsio, mio |)
in
    if ~pass then exit(1)
end
