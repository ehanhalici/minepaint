// src/x11/visual_box.sats
// GLX gorsel bilgisi (`XVisualInfo *`) sahipli C tutamacidir: glXChooseVisual uretir (gl/glx.sats, `[l:agez]`),
// XFree tuketir (x11/x_io.sats vis_free, `{l:agz}`); NULL tutamac vis_drop_null ile dusurulur. `assume` YOKTUR.
// Kullanicilar `!Vis` odunc alir; `visual`/`depth` alanlari x11/xlib_copy.sats ile XVisualInfo degerine kopyalanir.
absvtype VisAt(l:addr) = ptr(l)
vtypedef Vis = [l:agz] VisAt(l)
