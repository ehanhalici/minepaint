// NULL olabilen nesne, varligi sorulmadan (obj_some) istege verilemez: protokol hatasi baglantiyi koparirdi.
// modul: win_wl
// beklenen: unsolved constraint: .*S2Eapp\(S2Ecst\(>\); S2EVar\(.*S2Eintinf\(0\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"

fn bad(o: !Bytes(OUT_CAP), s: OptId(K_wl_surface)):<!wrt> int(8) = wl_surface_commit(o, 0, s)
