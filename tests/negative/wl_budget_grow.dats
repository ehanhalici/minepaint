// Acilis bekleyisinin butcesi her turda azalir: yenilenen butceyle ozyineleme olcusu dusmez.
// modul: win_wl
// beklenen: termetric being strictly decreasing
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/link_pure.sats"

fun bad{i,b:nat | i <= IDLE_TURNS; b <= BUSY_TURNS} .<i + b>. (b: Budget(i, b)):<> bool =
    if budget_left(b) then bad(@{idle = IDLE_TURNS, busy = BUSY_TURNS}) else false
