// G09/G27: katalog ayar kodu tablosu SettingIx (< 65) saklar: aralik disi kod iceren tablo derlenmez. Eskiden
// setting_of calisma zamaninda denetleyip olumcul duruyordu.
// modul: brushes
// beklenen: unsolved constraint: .*S2Ecst\(<\); S2EVar\([0-9]+->S2Eintinf\(65\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "brushes/brush_helpers.hats"

fn bad(): arrayptr(SettingIx, 2) = arrayptr_make_arrpsz($arrpsz{SettingIx}(64, 65))
