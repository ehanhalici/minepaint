// src/surf_cpu_win32/gdi_send.dats
// Bellekteki goruntunun GDI ile gonderimi (yuz: gdi_send.sats). Donusler burada bir kez siniflandirilir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/capability.sats"
staload "sys/ret.sats"
staload "win/image_box.sats"
staload "win_win32/hwnd.sats"
staload "gfx_cpu/frame_pure.sats"
staload "surf_cpu_win32/gdi.sats"
staload "surf_cpu_win32/gdi_pure.sats"
staload "surf_cpu_win32/gdi_send.sats"

fn dib_header{w,r:pos | w <= IMAGE_SIDE; r <= IMAGE_SIDE}(bi: &DibInfo(w, r)? >> DibInfo(w, r), w: int(w), r: int(r)):<!wrt> void = let
    val zero = g1int2uint_int_uint(DIB_PLAIN)
    val () = bi.bmiHeader.biSize := g1int2uint_int_uint(DIB_HEAD_SIZE)
    val () = bi.bmiHeader.biWidth := w
    val () = bi.bmiHeader.biHeight := bounded_neg(r)
    val () = bi.bmiHeader.biPlanes := DIB_PLANES
    val () = bi.bmiHeader.biBitCount := DIB_BITS
    val () = bi.bmiHeader.biCompression := zero
    val () = bi.bmiHeader.biSizeImage := zero
    val () = bi.bmiHeader.biXPelsPerMeter := 0
    val () = bi.bmiHeader.biYPelsPerMeter := 0
    val () = bi.bmiHeader.biClrUsed := zero
in
    bi.bmiHeader.biClrImportant := zero
end

// Goruntunun [x0, x1) x [y0, y1) dikdortgeni pencerede ayni yere. Donus: satirlarin hepsi gitti mi.
fn rect_send{h,l:agz}{w,g:pos | w <= IMAGE_SIDE; g <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}{x0,x1,y0,y1:nat |
    x0 < x1;
    x1 <= w;
    y0 < y1;
    y1 <= g
}(
    cio: !WIN_IO(0), dc: !dc_v(h, l) | p: ptr(l),
    px: !ImagePx(n),
    d: ImageDim(w, g, n),
    x0: int(x0),
    x1: int(x1),
    y0: int(y0),
    y1: int(y1)
):<!exn,!ref,!wrt> bool = let
    val @(_ | w, _) = d
    val [o:int,m:int] @(_, size | b) = band_of(d, x0, x1, y0, y1)
    var bi: DibInfo(w, band_rows(y0, y1))
    val () = dib_header(bi, w, b.rows)
    val a = ptrcast(px)
    prval pf = arrayptr_takeout(px)
    prval @(above, rest) = array_v_split{WinPixel}{..}{..}{o}(pf)
    val r = SetDIBitsToDevice(
        cio, dc, rest, size |
        p, x0, y0, b.cols, b.tall, x0, 0, g1int2uint_int_uint(0), b.lines, ptr_add<WinPixel>(a, b.off), bi, g1int2uint_int_uint(DIB_COLORS)
    )
    prval () = arrayptr_addback(array_v_unsplit(above, rest) | px)
in
    ret_eq(r, b.rows)
end

// Bos dikdortgen gonderilmez.
fn clip_send{h,l:agz}{w,g:pos | w <= IMAGE_SIDE; g <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    cio: !WIN_IO(0), dc: !dc_v(h, l) | p: ptr(l), px: !ImagePx(n), d: ImageDim(w, g, n), k: ClipIn(w, g)
):<!exn,!ref,!wrt> bool = let
    val x0 = k.x0
    val x1 = k.x1
    val y0 = k.y0
    val y1 = k.y1
in
    if edges_span(x0, x1, y0, y1) then rect_send(cio, dc | p, px, d, x0, x1, y0, y1) else true
end

fn pair_send{h:agz}{w,g:pos | w <= IMAGE_SIDE; g <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    cio: !WIN_IO(0) | win: HwndAt(h), px: !ImagePx(n), d: ImageDim(w, g, n), a: ClipIn(w, g), b: ClipIn(w, g)
):<!exn,!ref,!wrt> SendFate = let
    val (got | p) = GetDC(cio | win)
in
    if ptr_isnot_null(p) then let
        prval Some_v(dc) = got
        val ok_a = clip_send(cio, dc | p, px, d, a)
        val ok_b = clip_send(cio, dc | p, px, d, b)
        val released = ret_eq(ReleaseDC(cio, dc | win, p), 1)
    in
        send_fate(ret_both(ok_a, ok_b), released)
    end else let
        prval None_v() = got
    in
        SendNoDc()
    end
end

implement gdi_send(cio | win, px, d, a, b) =
    if ret_both(clip_is_none(a), clip_is_none(b)) then
        SendIdle()
    else if hwnd_is_open(win) then
        pair_send(cio | win, px, d, clip_in(a, d), clip_in(b, d))
    else
        SendNoDc()
