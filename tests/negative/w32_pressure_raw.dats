// Ham basinc (UINT32) araligi sinanmadan ornege yazilamaz.
// modul: win_win32
// beklenen: mismatch of static terms|unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "window/input.sats"
staload "win_win32/w32_pure.sats"

fn bad(p: int):<> W32Ev = w32_pen_ev(TipNib(), p, false)
