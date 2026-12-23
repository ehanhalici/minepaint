// Paylasilan bellek istemek MEM_IO ister: kanitsiz islev kosarken bellek isteyemez.
// modul: win_wl
// beklenen: proof arity mismatch: the function requires 2 proof arguments
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"
staload "win_wl/shm.sats"

fn bad(cio: !WIN_IO(0) | name: !Text(SHM_NAME_CAP)):<!exn,!ref,!wrt> [i:int | ~1 <= i] (FILE_HAS(i, 100) | FdAt(i)) = shm_object(cio | name, 100L)
