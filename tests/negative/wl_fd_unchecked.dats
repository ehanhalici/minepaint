// Acilip acilmadigi sorulmamis tanitici (fd_ok) sokete ya da mmap'e verilemez.
// modul: win_wl
// beklenen: unsolved constraint: .*S2Eapp\(S2Ecst\(>=\); S2EVar\(.*S2Eintinf\(0\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"

fn bad(f: FdSlot):<!exn,!ref,!wrt> int = c_close(f)
