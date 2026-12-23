// Okumak icin acilan dosyaya yazilamaz: kip tiptedir.
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(0\); S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"

fn bad{l:agz}(fsio: !FS_IO | f: !FileP(l, cf_session, fm_read), s: !Text(8)): bool = file_put(fsio | f, s)
