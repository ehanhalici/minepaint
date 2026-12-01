// G09/G27: firca katalog tablolari tipli ogeler tasir (brush_helpers.hats Span(n) = [lo, hi), lo <= hi <= n): ters
// aralik iceren tablo derlenmez. Eskiden table_span calisma zamaninda denetleyip olumcul duruyordu.
// modul: brushes
// beklenen: unsolved constraint: .*S2Ecst\(<=\); S2EVar\([0-9]+->S2Eintinf\(3\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "brushes/brush_helpers.hats"

fn bad(): arrayptr(Span(10), 2) = arrayptr_make_arrpsz($arrpsz{Span(10)}(@(0, 3), @(3, 2)))
