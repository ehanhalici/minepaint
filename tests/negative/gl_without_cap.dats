// G21/G27: gl* cagrisi GL_IO (WIN_IO(1)) kaniti olmadan yapilamaz (X_IO = WIN_IO(0) kaniti da yerine gecmez).
// modul: gfx
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(0\); S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "gfx_gl/gl_io.sats"
staload "win_x11/x_io.sats"

fn bad(xio: !X_IO | ): void = glClear(xio | 0)
