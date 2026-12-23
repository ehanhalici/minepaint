// Istek yazma tamponuna sigdigi kanitlanmadan yazilamaz.
// modul: win_wl
// beklenen: unsolved constraint: .*S2Eintinf\(8\)\), S2Eintinf\(8192\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"

fn bad{m:nat | m <= OUT_CAP}(o: !Bytes(OUT_CAP), m: int(m), s: ObjId(K_wl_surface)):<!wrt> int(m + 8) = wl_surface_commit(o, m, s)
