// G21/G27: X_IO (WIN_IO(0)) isteyen X11 cagrisina FS_IO (ENV_IO(2)) kaniti verilemez: farkli sahiplerin view'lari.
// modul: win
// beklenen: The needed term is: S2Eapp\(S2Ecst\(WIN_IO\); S2Eintinf\(0\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "sys/fs_io.sats"
staload "win_x11/display_box.sats"
staload "win_x11/x_io.sats"

fn bad(fsio: !FS_IO | dpy: !Display): int = XPending(fsio | dpy)
