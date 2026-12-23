// Yerine koyma, diske indirme ve kapanis kaniti (COMMITTED) olmadan yapilamaz: yalniz kapatilmis dosya yetmez.
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(COMMITTED\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"

fn bad(fsio: !FS_IO | f: File(cf_session_tmp, fm_create), a: !Text(512), b: !Text(512)): bool =
    if file_close_ok(fsio | f) then config_replace(fsio, unit_v() | a, 512, b, 512) else false
