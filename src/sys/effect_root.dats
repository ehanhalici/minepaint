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

// Ortam yetkisi (sys/capability.sats): LOG/CLOCK/FS kanitlarini yalniz bu dosya uretip yakabilir (G03 tek sahip).
assume CAP_AUTH_ENV = unit_p

implement env_open() =
    (cap_mint(OWN_LOG(), unit_p()), cap_mint(OWN_CLOCK(), unit_p()), cap_mint(OWN_FS(), unit_p()) | ())

// Kapanis: kanitlar yakilmadan once G25 ayirici sayaclari (MINEPAINT_MEMCHECK=1|2 ise) LOG_IO ile yazilir.
// Surecin son tahsis/serbest birakma noktasi burasidir: env_close'tan sonra main yalniz donus kodunu dondurur.
implement env_close(logio, clk, fsio |) = let
    val () = mem_live_report(logio, fsio | )
    prval () = cap_burn(OWN_LOG(), unit_p(), logio)
    prval () = cap_burn(OWN_CLOCK(), unit_p(), clk)
    prval () = cap_burn(OWN_FS(), unit_p(), fsio)
in
    ()
end
