// G21/G27: cizim ara katmaninin islevi kanitsiz cagrilamaz: GFX_IO (WIN_IO(1)) yalniz yuzey acikken vardir ve X_IO
// (WIN_IO(0)) yerine gecmez.
// modul: gfx
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(0\); S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "win_x11/x_io.sats"

fn bad(xio: !X_IO | g: !Gfx):<!exn,!ref,!wrt> void = gfx_canvas_end(xio | g)
