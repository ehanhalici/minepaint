// Geri al isaretleri: sayfasi olmayan yama yuvasi sorulamaz; sayfa sayisi Marks(k) tipindedir (yuva < 256 k).
// modul: canvas
// beklenen: unsolved constraint: .*S2Ecst\(<\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/mark_pure.sats"

fn bad(m: !Marks(1)):<> bool = mark_has(m, 256, 0, 0)
