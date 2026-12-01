// G14/G27: firca listesi kaydirma konumu tipte [0, BRUSH_LIST_MAX] (ui.sats ScrollPos): negatif konum yazilamaz.
// modul: ui
// beklenen: unsolved constraint: .*S2Ecst\(>=\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "ui/ui.sats"

fn scroll_up(u: &UiState): void = u.brush_scroll := ~1
