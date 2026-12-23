// src/win_x11/visual_box.sats
// Gorsel bilgisi (`XVisualInfo *`) sahipli C tutamacidir: cizim arka ucu uretir (src/gfx_*, `[l:agez]`),
// XFree tuketir (win_x11/x_io.sats vis_free, `{l:agz}`); NULL tutamac vis_drop_null ile dusurulur. `assume` YOKTUR.
// Kullanicilar `!Vis` odunc alir; `visual`/`depth` alanlari win_x11/xlib_copy.sats ile XVisualInfo degerine kopyalanir.
staload "win_x11/display_box.sats"

absvtype VisAt(l:addr) = ptr(l)
vtypedef Vis = [l:agz] VisAt(l)

// Xlib/GLX'in dondurdugu tutamacin siniflandirmasi: NULL -> None_vt (kaynak yoktur), aksi Some_vt. Ham X yuzunu ice
// alamayan cizim arka uclari (check_modules M005) bunu kullanir.
fun vis_opt{l:agez}(v: VisAt(l)):<!wrt> Option_vt(Vis) = "ext#vis_opt"
typedef ScreenNo = int   // X ekran numarasi (XDefaultScreen)
// Varsayilan ekranin numarasi (ayni nedenle burada).
fun default_screen(d: !Display):<> ScreenNo = "ext#default_screen"
