// src/gfx/gfx_win.sats
// Cizim yuzeyinin pencere yarisi: pencerenin bicimi, yuzeyi pencereye baglama, sunma. Yalniz window/window.dats kullanir
// (kaniti o dosya uretir: WIN_IO'nun tek assume sahibi). Gerceklemesi hem cizime hem pencere sistemine baglidir: her
// birlesimin kendi dizini vardir (src/surf_<cizim>_<pencere>) ve yalniz secilen derlenir. GfxWin o birlesimin dogrusal
// kaynagidir (surf_state.sats: GLX baglami, X grafik baglami ...). Basarisizlik nedenini gercekleme kendi log satiriyla
// yazar; pencere tarafi yalniz o ana kadar edindigi kaynaklari birakir.
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "gfx/gfx.sats"
staload "win/win.sats"
staload "surf_state.sats"

vtypedef GfxWin = GfxSurface

// Pencere bu bicimle acilir (X11: gorsel). None_vt: uygun bicim yok.
fun gfx_win_config(logio: !LOG_IO | l: !WinLink):<!exn,!ref,!wrt> Option_vt(WinCfg) = "ext#gfx_win_config"
// Yuzey islemleri pencere sistemine de konusabilir: CONN_IO'yu odunc alirlar.
fun gfx_win_open(
    logio: !LOG_IO, cio: !CONN_IO | l: !WinLink,
    cfg: !WinCfg,
    id: WinId
):<!exn,!ref,!wrt> Option_vt(GfxWin) = "ext#gfx_win_open"
fun gfx_win_close(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, w: GfxWin):<!exn,!ref,!wrt> void = "ext#gfx_win_close"
// Cizilen kareyi pencereye tasir.
fun gfx_win_present(
    gio: !GFX_IO, cio: !CONN_IO | c: !WinConn,
    w: !GfxWin,
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_win_present"
