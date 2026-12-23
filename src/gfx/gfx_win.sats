// src/gfx/gfx_win.sats
// Cizim yuzeyinin pencere yarisi: gorsel secimi, yuzeyi pencereye baglama, sunma. Yalniz window/window.dats kullanir
// (kaniti o dosya uretir: WIN_IO'nun tek assume sahibi). GfxWin arka ucun dogrusal pencere kaynagidir (gfx_gl: GLX
// baglami; gfx_cpu: X grafik baglami). Basarisizlik nedenini arka uc kendi log satiriyla yazar; pencere tarafi yalniz
// o ana kadar edindigi kaynaklari birakir.
staload "x11/display_box.sats"
staload "x11/visual_box.sats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "gfx/gfx.sats"
staload "gfx_state.sats"

vtypedef GfxWin = GfxSurface

fun gfx_win_visual(
    logio: !LOG_IO | d: !Display,
    screen: int
):<!exn,!ref,!wrt> Option_vt(Vis) = "ext#gfx_win_visual"
// Yuzey islemleri X sunucusuna da konusabilir: X_IO'yu (x11/x_io.sats, WIN_IO(0)) odunc alirlar.
fun gfx_win_open(
    logio: !LOG_IO, xio: !WIN_IO(0) | d: !Display,
    v: !Vis,
    win: ulint
):<!exn,!ref,!wrt> Option_vt(GfxWin) = "ext#gfx_win_open"
fun gfx_win_close(logio: !LOG_IO, xio: !WIN_IO(0) | d: !Display, w: GfxWin):<!exn,!ref,!wrt> void = "ext#gfx_win_close"
// Cizilen kareyi pencereye tasir.
fun gfx_win_present(
    gio: !GFX_IO, xio: !WIN_IO(0) | d: !Display,
    win: ulint,
    w: !GfxWin,
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_win_present"
