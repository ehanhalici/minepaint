// Basarisiz file_commit kanit vermez: sonuc denetlenmeden yerine konamaz.
// modul: sys
// beklenen: pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"

fn bad(fsio: !FS_IO | f: File(cf_session_tmp, fm_create), a: !Text(512), b: !Text(512)): bool = let
    val (pf | _) = file_commit(fsio | f)
    prval Some_v(done) = pf
in
    config_replace(fsio, done | a, 512, b, 512)
end
