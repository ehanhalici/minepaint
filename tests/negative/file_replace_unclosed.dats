// Kapanmamis dosya yerine konamaz: acik tutamac tuketilmeden kalir (file_commit onu tuketir).
// modul: sys
// beklenen: \[f\$[0-9]+\(-1\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"

fn bad(fsio: !FS_IO, done: COMMITTED(cf_session_tmp) | f: File(cf_session_tmp, fm_create), a: !Text(512), b: !Text(512)): bool =
    config_replace(fsio, done | a, 512, b, 512)
