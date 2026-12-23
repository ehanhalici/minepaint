// Tel sozcugu (isaretsiz) isaretli argumana cevrilmeden verilemez: genislik/konum int_of_word ile cozulur.
// modul: win_wl
// beklenen: The actual term is: S2Eapp\(S2Ecst\(g1uint_int_t0ype\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"

fn bad(o: !Bytes(OUT_CAP), t: ObjId(K_xdg_toplevel), w: Word):<!wrt> int(16) = xdg_toplevel_set_min_size(o, 0, t, w, 1)
