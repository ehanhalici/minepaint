// G07/G21/G27: odunc alinan LAYER_LIVE sahip disinda sessizce dusurulemez (claim bayragi takili kalirdi):
// cap_burn da sahibin CAP_AUTH_LAYER yetkisini ister; geri verme yalniz layer_stash/layer_destroy iledir.
// modul: canvas
// beklenen: The needed term is: S2Ecst\(CAP_AUTH_LAYER\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "canvas/layer_view.sats"

fn drop{l:nat | l < LAYER_CAP}(pf: LAYER_LIVE(l) | l: int(l)): void = let
    prval () = cap_burn(OWN_LAYER(), unit_p(), pf)
in
    ()
end
