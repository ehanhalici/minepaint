// tests/os/ticks.dats
// modul: sys
// ticks_seconds 10 MHz'te (Windows 10'un QPC sikligi) TARAMAYLA: bir saniyenin 10^7 adiminin hepsi kabul edilir, saniye
// kesri [0, 1) icindedir ve adimla azalmaz. CBMC ispatinin disinda kalan tek adim budur (tests/proofs/os_win.c).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "os_win/os_win_pure.sats"

// n: kalan adim; adim = 10^7 - n
fun rising{n:nat | n <= 10000000} .<n>. (n: int(n), last: double): bool =
    if n > 0 then let
        val @(ok, t) = ticks_seconds(i2sz(10000000 - n), i2sz(10000000))
    in
        if ok && t >= last && t < 1.0 then rising(n - 1, t) else false
    end else
        true

implement main0() =
    if rising(10000000, 0.0) then
        println!("ok   10 MHz: 10000000 adimin hepsinde zaman azalmaz")
    else let
        val () = println!("FAIL 10 MHz: zaman azaldi ya da ret")
    in
        exit(1)
    end
