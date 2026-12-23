// src/sys/effect_root.dats
// Ortam etkilerinin koku: LOG, CLOCK, FS ve MEM surec boyunca vardir (sunucu/baglam gibi acilip kapanmaz);
// kanitlari yalniz burada uretilir ve tuketilir. Program girisi (window_create_and_run) bir kez alir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/mem_io.sats"
staload "sys/effect_root.sats"

// Ortam etki kanitlari (sys/capability.sats ENV_IO): temsil yalniz bu dosyada acik (G03 tek sahip) ve yerel bir
// dataview'dur; kanitlari yalniz env_open uretir, env_close tuketir. Tur indeksi dataview'dadir: LOG/CLOCK/FS/MEM bu
// dosyada da birbirinin yerine gecmez.
// DEGISMEZ: ENV_IO kanitlari surec basina tam bir kez (env_open) uretilir ve env_close'da tuketilir; ortam (stderr,
// saat, dosya sistemi) surec boyunca kullanilabilir. INDIRGENEMEZ: sahip disinda uretilemezlik ancak temsilin gizli
// olmasiyla saglanir; ATS'te bunun tek mekanizmasi abstype + assume'dur (bkz. window/window.dats WIN_IO).
dataview env_eff(int) =
    | EFF_LOG(0) of ()
    | EFF_CLOCK(1) of ()
    | EFF_FS(2) of ()
    | EFF_MEM(3) of ()

assume ENV_IO(k:int) = env_eff(k)

implement env_open() = (EFF_LOG(), EFF_CLOCK(), EFF_FS(), EFF_MEM() | ())

// Kapanis: kanitlar yakilir. Surecin son tahsis/serbest birakma noktasi burasidir: env_close'tan sonra main yalniz
// donus kodunu dondurur (sizinti denetimi LeakSanitizer'in cikis taramasidir).
implement env_close(logio, clk, fsio, mio |) = let
    prval EFF_LOG() = logio
    prval EFF_CLOCK() = clk
    prval EFF_FS() = fsio
    prval EFF_MEM() = mio
in
    ()
end
