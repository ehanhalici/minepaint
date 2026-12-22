// G21/G27: bir sahibin kaniti baska sahibin view'una donusturulemez: ortam kaniti (FS_IO = ENV_IO(2),
// sys/effect_root.dats) cizim kaniti (GFX_IO = WIN_IO(1), yalniz window.dats) yerine gecmez; iki view farkli soyut
// sabitlerdir ve turleri ayri dataview'lardadir.
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(WIN_IO\); S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/fs_io.sats"
staload "gfx/gfx.sats"

fn forge(fs: FS_IO | ): (GFX_IO | void) = (fs | ())
