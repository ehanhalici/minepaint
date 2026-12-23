// src/surf_cpu_x11/surf_cpu_x11.dats
// CPU ciziminin X11 pencere yarisi (yuz: gfx/gfx_win.sats): 24 bit TrueColor gorsel, X grafik baglami, goruntunun degisen
// dikdortgenlerinin gonderimi (win_x11/image.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/ret.sats"
staload "sys/log_io.sats"
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"
staload "win/image_box.sats"
staload "win_x11/gc_box.sats"
staload "win_x11/image.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "win/win.sats"
staload "win_state.sats"
staload "surf_state.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_state.sats"
staload "gfx_cpu/scene_pure.sats"
staload "gfx_cpu/surf_pure.sats"

implement gfx_win_config(logio | d) =
    case+ truecolor_visual(d) of
    | ~Some_vt(v) => Some_vt(v)
    | ~None_vt() => let
            val () = log_error(
                logio |
                "{\"level\":\"error\",\"event\":\"cpu_visual\",\"status\":\"failed\",\"reason\":\"no_matching_visual\",\"fallback\":\"app_create_aborted\"}"
            )
        in
            None_vt()
        end

implement gfx_win_open(logio, xio | d, v, id) =
    case+ gc_open(xio | d, id.win) of
    | ~Some_vt(gc) => Some_vt(gc)
    | ~None_vt() => let
            val () = log_error(
                logio |
                "{\"level\":\"error\",\"event\":\"cpu_surface\",\"status\":\"failed\",\"reason\":\"gc_failed\",\"fallback\":\"app_create_aborted\"}"
            )
        in
            None_vt()
        end

implement gfx_win_close(logio, xio | d, w) =
    if gc_close(xio | d, w) then
        ()
    else
        log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"x_free\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
        )

implement gfx_win_attach(gio | w, g) = gfx_init(gio | g)

// Bos dikdortgen gonderilmez.
fn send_clip{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:nat}(
    xio: !WIN_IO(0) | d: !Display,
    win: ulint,
    gc: !GcBox,
    px: !ImagePx(n),
    dim: ImageDim(w, h, n),
    c: Clip
):<!exn,!ref,!wrt> bool = let
    val k = clip_in(c, dim)
    val x0 = k.x0
    val x1 = k.x1
    val y0 = k.y0
    val y1 = k.y1
in
    if edges_span(x0, x1, y0, y1) then image_put(xio | d, win, gc, px, dim, x0, y0, x1, y1) else true
end

// Goruntu XPutImage ile dogrudan gonderilir: pencereye bagli bellek yoktur.
implement gfx_win_fit(mio, gio, xio, logio | c, s, w, h, g) = gfx_resize(mio, gio | w, h, g)

implement gfx_win_present(gio, xio | c, w, g) = let
    val+ @WIN_X11(d, id, _, _) = c
    val+ @GFX_BOX(r) = g
    val @(a, b) = scene_send(r.sc)
    val+ @SURF(dim, frame, _) = r.surf
    val ok_a = send_clip(xio | d, id.win, w, frame, dim, a)
    val ok_b = send_clip(xio | d, id.win, w, frame, dim, b)
    prval () = fold@(r.surf)
    val () = scene_sent(r, ret_both(ok_a, ok_b))
    prval () = fold@(g)
    prval () = fold@(c)
in
    ()
end
