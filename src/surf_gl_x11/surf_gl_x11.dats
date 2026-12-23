// src/surf_gl_x11/surf_gl_x11.dats
// OpenGL ciziminin X11 pencere yarisi (yuz: gfx/gfx_win.sats): GLX gorseli, baglam yasam dongusu, tampon takasi.
// Baglam sahipli C tutamacidir (GlCtx); hata yolunda birakmamak derleme hatasidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/ret.sats"
staload "sys/log_io.sats"
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "win/win.sats"
staload "win_state.sats"
staload "surf_state.sats"
staload "surf_gl_x11/glctx_box.sats"
staload "surf_gl_x11/glx.sats"

implement gfx_win_config(logio | d) = let
    var att = @[int][5] (GLX_RGBA, GLX_DEPTH_SIZE, 16, GLX_DOUBLEBUFFER, 0)
in
    case+ vis_opt(glXChooseVisual(d, default_screen(d), addr@ att)) of
    | ~Some_vt(v) => Some_vt(v)
    | ~None_vt() => let
            val () = log_error(
                logio |
                "{\"level\":\"error\",\"event\":\"glx_visual\",\"status\":\"failed\",\"reason\":\"no_matching_visual\",\"fallback\":\"app_create_aborted\"}"
            )
        in
            None_vt()
        end
end

fn context_missing(logio: !LOG_IO | ):<!exn,!ref,!wrt> Option_vt(GfxWin) = let
    val () = log_error(
        logio |
        "{\"level\":\"error\",\"event\":\"glx_context\",\"status\":\"failed\",\"reason\":\"create_failed\",\"fallback\":\"app_create_aborted\"}"
    )
in
    None_vt()
end

// Baglam olustu; pencereye baglanamazsa GL cagrilari gecersiz olurdu: baglam birakilir.
fn context_activate(logio: !LOG_IO | d: !Display, win: ulint, c: GlCtx):<!exn,!ref,!wrt> Option_vt(GfxWin) =
    if ret_nonzero(glXMakeCurrent(d, win, c)) then
        Some_vt(c)
    else let
        val () = log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"glx_make_current\",\"status\":\"failed\",\"reason\":\"make_current_failed\",\"fallback\":\"app_create_aborted\"}"
        )
        val () = glXDestroyContext(d, c)
    in
        None_vt()
    end

implement gfx_win_open(logio, xio | d, v, id) = let
    val c = glXCreateContext(d, v, the_null_ptr, GL_TRUE)
in
    if glctx_isnot_null(c) then
        context_activate(logio | d, id.win, c)
    else if glctx_drop_null(c) then
        context_missing(logio | )
    else
        context_missing(logio | )
end

// glXMakeCurrent(dpy, None, NULL) basarisizligi (Bool False: baglanti/surucu hatasi) gorunur ret olarak loglanir; geri
// donus yolu yoktur, baglam yine yikilir (glXDestroyContext baglami gecerli olmayinca erteler).
implement gfx_win_close(logio, xio | d, w) = let
    val released = ret_nonzero(glXMakeCurrentNone(d, 0UL, the_null_ptr))
    val () =
        if released then
            ()
        else
            log_error(
                logio |
                "{\"level\":\"warn\",\"event\":\"glx_release\",\"status\":\"rejected\",\"reason\":\"make_current_none_failed\",\"fallback\":\"destroy_context\"}"
            )
in
    glXDestroyContext(d, w)
end

implement gfx_win_attach(gio | w, g) = gfx_init(gio | g)

// Pencere tamponlari GLX'indir: pencereye bagli bellek yoktur.
implement gfx_win_fit(mio, gio, xio, logio | c, s, w, h, g) = gfx_resize(mio, gio | w, h, g)

implement gfx_win_present(gio, xio | c, w, g) = let
    val+ @WIN_X11(d, id, _, _) = c
    val () = glXSwapBuffers(d, id.win)
    prval () = fold@(c)
in
    ()
end
