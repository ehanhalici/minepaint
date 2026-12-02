// G03/G27: uygulama kutusu (MpApp) saydam datavtype'tir ama uydurulamaz: alanlari sahipli C tutamaclaridir (Display,
// GlCtx) ve onlar yalniz window/window.dats'ta (display_open / glctx_create) uretilir; ham ptr Display yerine gecmez.
// modul: window
// beklenen: The needed term is: S2Eapp\(S2Ecst\(DisplayAt\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "x11/x_io.sats"
staload "window/app_box.sats"

fn bad(gl: ptr, xs: Xi2State): MpApp = APP_BOX(the_null_ptr, 0UL, gl, 0UL, 0UL, xs)
