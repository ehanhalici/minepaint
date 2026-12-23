// Sonlandiricisi olmayan genis tampon yol olarak verilemez.
// modul: sys
// beklenen: The needed term is: S2Etyrec\(flt0; npf=-1; 0=S2Eapp\(S2Ecst\(wide_cap\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

fn bad{l:addr}(fsio: !FS_IO, pf: !array_v(wch, l, 260) | p: ptr(l)): int = c_delete_file(fsio, pf | p)
