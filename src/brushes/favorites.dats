#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
staload "brushes/brush_sets.sats"

// favorites: bos set (sayi 0). Cagiranlar indeksi [0, sayi) araligina karsi denetler; bu yuzden ad/uygulama
// cagrisi her zaman aralik disidir ve diger setlerle ayni sekilde tasarim ihlalidir (sessiz "" / etkisiz yok).
implement favorites_brush_count() = 0

implement favorites_brush_name(i) = anth_die_box{string}(DieContractViolation())

implement favorites_apply(pf | b, i, ba) = anth_die_void(DieContractViolation())
