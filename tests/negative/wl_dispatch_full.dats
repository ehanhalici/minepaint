// Olay kuyrugunda EV_ROOM yer oldugu kanitlanmadan mesaj islenemez: olay atilamaz ve dizi disina yazilamaz.
// modul: win_wl
// beklenen: unsolved constraint: .*S2Eintinf\(8\)\), S2Eintinf\(512\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"
staload "sys/screen_px.sats"
staload "ui/ui.sats"
staload "win_wl/wl_pure.sats"

fn bad{n:nat | n <= EVQ_CAP}(r: &WlRec, n: int(n)):<!wrt> int = let
    val p = wl_dispatch(r, IF_wl_display(), 1u, 0, 8, 0, n, 0)
in
    p.n
end
