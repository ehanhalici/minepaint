// G21/G27: yetki -> tur iliskisi (CAP_OWNER) tiptedir: LAYER yetkisini tutan bir sahip bile MAPPING kaniti
// uretemez (OWN_LAYER turu 3'e sabitler, MAP_LIVE 7 ister).
// modul: draw_engine
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(3\); S2Eintinf\(7\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "draw_engine/mapping_view.sats"

fn forge(auth: CAP_AUTH_LAYER | ): (MAP_LIVE(0) | int(0)) = (cap_mint(OWN_LAYER(), auth) | 0)
