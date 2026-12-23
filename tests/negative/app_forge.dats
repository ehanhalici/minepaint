// G03/G27: uygulama kutusu (MpApp) saydam datavtype'tir ama uydurulamaz: alanlari sahipli kaynaklardir (WinConn, GfxWin)
// ve onlari yalniz window/window.dats edinir (win_link_open / gfx_win_open); ham isaretci baglantinin yerine gecmez.
// modul: window
// beklenen: The needed term is: S2Ecst\(WinConnState\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx/gfx_win.sats"
staload "window/app_box.sats"
staload "ui/ui.sats"

fn bad(w: GfxWin, s: ScaleRead): MpApp = APP_BOX(the_null_ptr, w, s)
