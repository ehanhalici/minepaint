// Dosya taniticisi iki kez kapatilamaz: numara o arada baska bir dosyanin olabilirdi.
// modul: win_wl
// beklenen: the linear dynamic variable \[f\$[0-9]+\([0-9-]+\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"

fn bad{i:nat}(f: FdAt(i)):<!exn,!ref,!wrt> int = let
    val a = c_close(f)
in
    c_close(f)
end
