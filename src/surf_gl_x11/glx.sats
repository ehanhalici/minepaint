// src/surf_gl_x11/glx.sats
// GLX sinir yuzu: `glX*` bildirimleri ve GLX_* sabitleri YALNIZ burada (kural R9). Ekran/baglam yasam dongusu
// cagrilari (glXCreateContext, glXDestroyContext) yalniz window.dats'tan yapilir (kural R14).
// Kuruculari dogrudan sahipli tutamac tiplerinde baglanir (assume yok): glXChooseVisual `[l:agez] VisAt(l)`,
// glXCreateContext `[l:agez] GlCtxAt(l)` (NULL = basarisiz; window.dats *_isnot_null ile ayirir); glXDestroyContext
// NULL olmayan GlCtx'i tuketir, digerleri `!Display` / `!GlCtx` odunc alir.
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"
staload "surf_gl_x11/glctx_box.sats"

// GLX gorsel secim ozellikleri ve glXCreateContext'in "dogrudan baglam" bayragi (C makrolari).
val GLX_RGBA: int = "mac#GLX_RGBA"
val GLX_DEPTH_SIZE: int = "mac#GLX_DEPTH_SIZE"
val GLX_DOUBLEBUFFER: int = "mac#GLX_DOUBLEBUFFER"
val GL_TRUE: int = "mac#GL_TRUE"

fun glXChooseVisual{ld:agz}(
    dpy: !DisplayAt(ld),
    screen: int,
    attrib: ptr
):<!exn,!ref,!wrt> [l:agez] VisAt(l) = "mac#glXChooseVisual"
fun glXCreateContext{ld:agz}{lv:agz}(
    dpy: !DisplayAt(ld),
    vi: !VisAt(lv),
    share: ptr(null),
    direct: int
):<!exn,!ref,!wrt> [l:agez] GlCtxAt(l) = "mac#glXCreateContext"
fun glctx_isnot_null{l:addr}(c: !GlCtxAt(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
// NULL baglam kaynak degildir: prelude'un yan etkisiz C testiyle tuketilir (win_x11/x_io.sats display_drop_null ile ayni).
fun glctx_drop_null{l:addr | l <= null}(c: GlCtxAt(l)):<> bool(l <= null) = "mac#atspre_ptr_is_null"
// Basarida True (sifirdan farkli), basarisizlikta False; sonuc window.dats'ta denetlenir.
fun glXMakeCurrent{ld:agz}{lc:agz}(
    dpy: !DisplayAt(ld),
    drawable: ulint,
    ctx: !GlCtxAt(lc)
):<!exn,!ref,!wrt> int = "mac#glXMakeCurrent"
// glXMakeCurrent(dpy, None, NULL): baglami birakir (ayni C islevi; baglam NULL tipte, drawable cagiranda 0).
fun glXMakeCurrentNone{ld:agz}(
    dpy: !DisplayAt(ld),
    drawable: ulint,
    ctx: ptr(null)
):<!exn,!ref,!wrt> int = "mac#glXMakeCurrent"
fun glXSwapBuffers{ld:agz}(
    dpy: !DisplayAt(ld),
    drawable: ulint
):<!exn,!ref,!wrt> void = "mac#glXSwapBuffers"
fun glXDestroyContext{ld:agz}{l:agz}(
    dpy: !DisplayAt(ld),
    ctx: GlCtxAt(l)
):<!exn,!ref,!wrt> void = "mac#glXDestroyContext"
