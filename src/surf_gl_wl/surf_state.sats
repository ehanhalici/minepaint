// src/surf_gl_wl/surf_state.sats
// OpenGL + Wayland: cizim yuzeyi bilesimcinin ekran kartinda ayrilan GBM yuzeyidir (gfx/gfx_win.sats GfxWin). Gorunumlerin
// sayilari birbirini tutar: aygitta 2 bagli (ekran + yuzey), ekranda 2 (baglam + EGL yuzeyi), yuzeyde a + b + c kilitli kare.
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"
staload "surf_gl_wl/gpu_line_pure.sats"

// Bir kare yeri: n = 1 ise yuzeyden kilitlenmis kare vardir (bilesimciye gosterildi ya da gosterilemeyip birakilacak).
viewtypedef FrameAt(s:addr, n:int) = [b:agez | n <= 0 || b > null] @(option_v(bo_v(b, s), n > 0) | int(n), ptr(b))

// Pencere boyundaki yuzey ve uzerindeki EGL yuzeyi (e).
viewtypedef Screen(l:addr, p:addr, e:addr) = [s:agz;a,b,c:nat | a <= 1; b <= 1; c <= 1] @(
    gsurf_v(s, l, a + b + c, 1), esurf_v(e, s, p) | ptr(s), ptr(e), FrameAt(s, a), FrameAt(s, b), FrameAt(s, c)
)
// Kart: w yururlukteki EGL yuzeyidir.
viewtypedef Card(i:int, l:addr, p:addr, c:addr, w:addr) = @(
    dev_v(l, i, 2), dpy_v(p, l, 2, w), ctx_v(c, p) | FdLent(i), ptr(l), ptr(p), ptr(c)
)
// Sunulan yuzey her zaman yururlukte olandir.
viewtypedef Gpu = [i:nat;l,p,c,e:agz] @(Card(i, l, p, c, e), Screen(l, p, e))

// size: yuzeyin boyu; config: EGL bicimi; count: mods'ta duran duzen sayisi (0: duzeni surucu secer);
// fit: son boyutlandirma; sent: son karenin sonucu; told: loga yansimis olan.
typedef CardInfo = @{size = Size, config = EglConfig, count = natLte(MOD_N), fit = FitFate, sent = FrameFate, told = FrameFate}
datavtype GfxSurface = GL_SURF of (Gpu, CardInfo, arrayptr(ulint, MOD_N))
