// Geri al gecmisi: iki parcali defter tek parcali piksel havuzuyla ayni kutuya konamaz (Past: k <= j).
// modul: canvas
// beklenen: unsolved constraint: .*S2Ecst\(<=\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/history_pure.sats"
staload "gfx/gfx.sats"
staload "canvas/past.sats"

fn bad(h: Hist(2), u: GfxUndo(1)):<!wrt> Past = PAST(h, u)
