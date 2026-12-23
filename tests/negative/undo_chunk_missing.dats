// CPU arka ucu: iki parcali havuzun yamasi tek parcali havuzda aranamaz; parca sayisi PatchIn(j) tipindedir (UndoPx(j) ile ayni j).
// modul: gfx
// beklenen: unsolved constraint: .*S2Ecst\(<\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/history_pure.sats"
staload "gfx_cpu/patch_kern_pure.sats"

fn bad(p: PatchIn(2)):<> natLt(1) = patch_chunk{1}(p)
