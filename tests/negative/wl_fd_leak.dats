// Acilan dosya taniticisi birakilmadan unutulamaz (dogrusal deger).
// modul: win_wl
// beklenen: the linear dynamic variable \[f\$[0-9]+\([0-9-]+\)\] needs to be consumed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"

fn bad():<!exn,!ref,!wrt> bool = let
    val f = c_socket(AF_UNIX, SOCK_STREAM, 0)
in
    fd_ok(f)
end
