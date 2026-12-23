// G07/G27: sahipli C tutamaci (XI2 cihaz listesi, assume'suz DevListAt(l)) iki kez serbest birakilamaz: ilk
// XIFreeDeviceInfo tuketir.
// modul: win
// beklenen: \[d\$[0-9]+\(-1\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_x11/devlist.sats"
staload "win_x11/x_io.sats"

fn twice{l:agz}(d: DevListAt(l)): void = let
    val () = XIFreeDeviceInfo(d)
in
    XIFreeDeviceInfo(d)
end
