// On-carpilmis tile duz alfa denklemiyle cizilemez: denklemin karisim satiri (kaynak kodlamasi) tipte tutmaz.
// modul: gfx
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/units.sats"
staload "gfx_dx/mix_pure.sats"

extern fun tile_mix{i:int}(m: Mix(i, ENC_PREMUL, ENC_OPAQUE)):<> MixRow
fn bad():<> MixRow = tile_mix(MixStraight())
