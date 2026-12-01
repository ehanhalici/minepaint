// G14/G27: kabugun cozdugu X olayinda pencere boyutu tipte ScreenExtent'tir (window/step_pure.sats XInput): X'ten gelen
// ham C int'i ayristirilmadan (sys/bounded_int.hats screen_extent_try, window/events.dats decode_size) saf adimin
// modeline yazilamaz.
// modul: window
// beklenen: mismatch of static terms
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/screen_px.sats"
staload "window/step_pure.sats"

fn configure_raw(m: &AppModel, raw_w: int): void = m.win_w := raw_w
