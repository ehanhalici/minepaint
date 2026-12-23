// Bellek isteyen islev MEM_IO'suz cagrilamaz: FS_IO (ENV_IO(2)) MEM_IO (ENV_IO(3)) yerine gecmez. Cizim ve arayuz yolu
// MEM_IO almadigi icin bellek isteyemez.
// modul: gfx
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(2\); S2Eintinf\(3\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/fs_io.sats"
staload "canvas/layer_box.sats"
staload "gfx/gfx.sats"

fn bad(fsio: !FS_IO, gio: !GFX_IO | t: TileIx, g: !Gfx):<!exn,!ref,!wrt> bool = gfx_tile_create(fsio, gio | t, 1, g)
