// Istek yalniz kendi arayuzundeki nesneye yazilir: isaretciye wl_surface.commit derlenmez (ObjId arayuzle indeksli).
// modul: win_wl
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(10\); S2Eintinf\(8\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"

fn bad(o: !Bytes(OUT_CAP), p: ObjId(K_wl_pointer)):<!wrt> int(8) = wl_surface_commit(o, 0, p)
