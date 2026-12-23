// src/win_x11/image.dats
// Bellekteki goruntunun gonderimi (yuz: win_x11/image.sats): gorsel, grafik baglami, XPutImage.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/ret.sats"
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"
staload "win_x11/event.sats"
staload "win_x11/x_io.sats"
staload "win/image_box.sats"
staload "win_x11/gc_box.sats"
staload "win_x11/image.sats"

// Sablonun yalniz maskede secilen alanlari okunur (libX11 VisUtil.c): kalanlari ATS bilmez ve okumaz.
implement truecolor_visual(d) = let
    var want: XVisualInfo
    var n: int = 0
    val () = want.screen := XDefaultScreen(d)
    val () = want.depth := 24
    val () = want.class := TRUE_COLOR
    val () = want.red_mask := 16711680UL
    val () = want.green_mask := 65280UL
    val () = want.blue_mask := 255UL
    val () = want.visual := the_null_ptr
in
    vis_opt(XGetVisualInfo(d, TRUECOLOR_MASK, want, n))
end

implement gc_open(xio | d, win) = let
    val gc = XCreateGC(xio | d, win, 0UL, the_null_ptr)
in
    if gc_isnot_null(gc) then
        Some_vt(gc)
    else if gc_drop_null(gc) then
        None_vt()
    else
        None_vt()
end

// XFreeGC 1 dondurur (libX11 FreeGC.c).
implement gc_close(xio | d, gc) = ret_eq(XFreeGC(xio | d, gc), 1)

// XInitImage'in okudugu alanlar (libX11 ImUtil.c); bicim sabittir, isaretci alanlari XInitImage kurar.
fn image_header{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:nat}(
    im: &XImage? >> XImage,
    px: !ImagePx(n),
    d: ImageDim(w, h, n)
):<!wrt> void = let
    val @(_ | w, h) = d
    val () = im.width := w
    val () = im.height := h
    val () = im.xoffset := 0
    val () = im.format := Z_PIXMAP
    val () = im.data := ptrcast(px)
    val () = im.byte_order := LSB_FIRST
    val () = im.bitmap_unit := 32
    val () = im.bitmap_bit_order := LSB_FIRST
    val () = im.bitmap_pad := 32
    val () = im.depth := 24
    val () = im.bytes_per_line := w * 4
    val () = im.bits_per_pixel := 32
    val () = im.red_mask := 16711680UL
    val () = im.green_mask := 65280UL
    val () = im.blue_mask := 255UL
in
    im.obdata := the_null_ptr
end

// Bos olmayan aralik [a, b)'nin uzunlugu.
fn width_of{a,b:nat | a < b; b <= IMAGE_SIDE}(a: int(a), b: int(b)):<> uint = g1int2uint_int_uint(b - a)

// XInitImage basari 1, XPutImage 0 dondurur (libX11 ImUtil.c, PutImage.c).
implement image_put(xio | d, win, gc, px, dim, x0, y0, x1, y1) = let
    var im: XImage
    val () = image_header(im, px, dim)
in
    if ret_nonzero(XInitImage(im)) then
        ret_zero(XPutImage(xio | d, win, gc, im, x0, y0, x0, y0, width_of(x0, x1), width_of(y0, y1)))
    else
        false
end
