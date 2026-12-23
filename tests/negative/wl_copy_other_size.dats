// Goruntu, boyu farkli bir ekran tamponuna kopyalanamaz.
// modul: win_wl
// beklenen: unsolved constraint
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"
staload "gfx_cpu/frame_pure.sats"

fn bad{l:addr}{w,h,n,m:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N; m <= IMAGE_N}(
    dst: !arrayptr(WinPixel, l, m), src: !ImagePx(n), d: ImageDim(w, h, n), c: Clip
):<!wrt> void = rect_copy(dst, src, d, c)
