// G21/G27: gl* cagrisi GL_IO kaniti olmadan yapilamaz (X_IO kaniti da yerine gecmez).
// modul: gl
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(11\); S2Eintinf\(10\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "gl/gl_io.sats"
staload "x11/x_io.sats"

fn bad(xio: !X_IO | ): void = glClear(xio | 0)
