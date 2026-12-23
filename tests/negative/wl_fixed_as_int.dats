// 24.8 sabit nokta konumu tam sayi argumanla karismaz (Fixed kaydi).
// modul: win_wl
// beklenen: The needed term is: S2Etyrec\(flt0; npf=-1; f8=S2Ecst\(Int32\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"
staload "sys/screen_px.sats"
staload "ui/ui.sats"
staload "win_wl/wl_pure.sats"

fn bad(v: Int32, q: ScaleQ):<> ScreenExtent = let
    val @(_, x) = phys_pos(v, q)
in
    0
end
