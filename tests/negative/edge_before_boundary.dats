// Ucgen kenari: sinirdan ONCEKI piksel icin "sagda" ispati uretilemez (col_after p <= q ister).
// modul: gfx
// beklenen: unsolved constraint: .*S2Ecst\(<=\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_cpu/edge_pure.sats"

prfn bad{ax,dy,n:int | 0 <= dy}(pf: COL(ax, dy, n, 0, 9, 5)): SIDE(ax, dy, n, 4, true) = col_after{ax,dy,n,0,9,5,4}(pf)
