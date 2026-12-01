// src/sys/effect_root.dats
// Ortam etkilerinin koku: LOG, CLOCK ve FS surec boyunca vardir (sunucu/baglam gibi acilip kapanmaz);
// kanitlari yalniz burada uretilir ve tuketilir. Program girisi (window_create_and_run) bir kez alir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/effect_root.sats"
staload "sys/mem_io.sats"

implement env_open() =
    (cap_mint{KIND_LOG,0}(), cap_mint{KIND_CLOCK,0}(), cap_mint{KIND_FS,0}() | ())

// Kapanis: kanitlar yakilmadan once G25 ayirici sayaclari (MINEPAINT_MEMCHECK=1|2 ise) LOG_IO ile yazilir.
// Surecin son tahsis/serbest birakma noktasi burasidir: env_close'tan sonra main yalniz donus kodunu dondurur.
implement env_close(logio, clk, fsio |) = let
    val () = mem_live_report(logio, fsio | )
    prval () = cap_burn(logio)
    prval () = cap_burn(clk)
    prval () = cap_burn(fsio)
in
    ()
end
