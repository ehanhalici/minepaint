// Ekran tamponunun boyu (h w) kanitsiz verilemez: havuz boyu ve satir adimi o kanittan turer.
// modul: win_wl
// beklenen: S2Eapp\(S2Ecst\(MUL_prop\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"
staload "sys/screen_px.sats"
staload "ui/ui.sats"
staload "win_wl/wl_pure.sats"

staload "win/image_box.sats"
fn bad{w,h:pos | w <= 8192; h <= 8192}(r: &WlRec, w: int(w), h: int(h)):<!wrt> bool = wl_shm_buffer(r, 0, @(w, h))
