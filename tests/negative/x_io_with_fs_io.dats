// G21/G27: X_IO isteyen X11 cagrisina FS_IO kaniti verilemez (CAP turu KIND_FS = 12, beklenen KIND_X = 11).
// modul: x11
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(12\); S2Eintinf\(11\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "sys/fs_io.sats"
staload "x11/display_box.sats"
staload "x11/x_io.sats"

fn bad(fsio: !FS_IO | dpy: !Display): int = XPending(fsio | dpy)
