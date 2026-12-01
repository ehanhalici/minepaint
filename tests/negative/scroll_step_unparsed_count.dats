// G14/G27: tekerlek adimi (sidebar_state.sats scroll_step) firca sayisinin tipte BRUSH_LIST_MAX ile sinirli oldugunu
// ister: katalogun sinirsiz [n:nat] sayisi ayristirilmadan (ix_try) verilemez.
// modul: ui
// beklenen: unsolved constraint: .*S2Ecst\(<=\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "ui/ui.sats"
staload "ui/sidebar_state.sats"

fn step{n:nat}(n: int(n), u: &UiState): void =
    u.brush_scroll := scroll_step(u.brush_scroll, 1, n, 1)
