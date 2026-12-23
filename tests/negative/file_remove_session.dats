// Yalniz gecici dosya silinebilir: oturum dosyasini silmek derlenmez.
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(0\); S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"

fn bad(fsio: !FS_IO | a: !Text(512)): bool = config_remove(fsio | a, 512, ConfigSession())
