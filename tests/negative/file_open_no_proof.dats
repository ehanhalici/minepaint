// Dosya cagrisi FS_IO kaniti ister: saat kaniti yetmez.
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(1\); S2Eintinf\(2\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"

fn bad(clk: !CLOCK_IO | a: !Text(512)): bool = config_dirs(clk | a, 512)
