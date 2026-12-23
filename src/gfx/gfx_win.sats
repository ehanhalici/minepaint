// src/gfx/gfx_win.sats
// Cizim yuzeyinin pencere yarisi: pencerenin bicimi, yuzeyi pencereye baglama, sunma. Yalniz window/window.dats kullanir
// (kaniti o dosya uretir: WIN_IO'nun tek assume sahibi). Gerceklemesi hem cizime hem pencere sistemine baglidir: her
// birlesimin kendi dizini vardir (src/surf_<cizim>_<pencere>) ve yalniz secilen derlenir. GfxWin o birlesimin dogrusal
// kaynagidir (surf_state.sats: GLX baglami, X grafik baglami ...). Basarisizlik nedenini gercekleme kendi log satiriyla
// yazar; pencere tarafi yalniz o ana kadar edindigi kaynaklari birakir.
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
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
// Yuzey acildiktan sonra, olay dongusunden once bir kez: cizim durumu yuzeyin aygitina baglanir ve acilista kurulacak
// kaynaklarini kurar (gfx/gfx.sats gfx_init). OpenGL'de aygit gecerli baglamdir, CPU'da yoktur; Direct3D'de yuzeyindir.
fun gfx_win_attach(gio: !GFX_IO | w: !GfxWin, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_win_attach"
fun gfx_win_close(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, w: GfxWin):<!exn,!ref,!wrt> void = "ext#gfx_win_close"
// Kare basinda, cizimden once: goruntu (gfx/gfx.sats gfx_resize; sonuc onundur) ve yuzeyin pencere boyutuna bagli bellegi
// (Wayland + CPU: paylasilan ekran tamponlari; gelmezse ekranda eski goruntu kalir, arka uc bir kez loglar) boyuna getirilir.
fun gfx_win_fit(
    mio: !MEM_IO, gio: !GFX_IO, cio: !CONN_IO, logio: !LOG_IO | c: !WinConn,
    s: !GfxWin,
    w: int,
    h: int,
    g: !Gfx
):<!exn,!ref,!wrt> SurfaceFate = "ext#gfx_win_fit"
// Cizilen kareyi pencereye tasir.
fun gfx_win_present(
    gio: !GFX_IO, cio: !CONN_IO | c: !WinConn,
    w: !GfxWin,
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_win_present"
