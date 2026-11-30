// src/gl/glx.sats
// GLX sinir yuzu: `glX*` bildirimleri ve GLX_* sabitleri YALNIZ burada (kural R9). Ekran/baglam yasam dongusu
// cagrilari (glXCreateContext, glXDestroyContext) yalniz window.dats'tan yapilir (kural R14).
// Ham ptr donusleri (null = basarisiz) yalniz window.dats'ta sahipli Vis/GlCtx'e muhurlenir; glXDestroyContext
// sahipli GlCtx'i tuketir, digerleri `!Display` / `!GlCtx` odunc alir.
staload "x11/display_box.sats"
staload "x11/visual_box.sats"
staload "gl/glctx_box.sats"

// GLX gorsel secim ozellikleri ve glXCreateContext'in "dogrudan baglam" bayragi (C makrolari).
val GLX_RGBA: int = "mac#GLX_RGBA"
val GLX_DEPTH_SIZE: int = "mac#GLX_DEPTH_SIZE"
val GLX_DOUBLEBUFFER: int = "mac#GLX_DOUBLEBUFFER"
val GL_TRUE: int = "mac#GL_TRUE"

fun glXChooseVisual(dpy: !Display, screen: int, attrib: ptr): ptr = "mac#glXChooseVisual"
fun glXCreateContext(dpy: !Display, vi: !Vis, share: ptr, direct: int): ptr = "mac#glXCreateContext"
// Basarida True (sifirdan farkli), basarisizlikta False; sonuc window.dats'ta denetlenir.
fun glXMakeCurrent(dpy: !Display, drawable: ulint, ctx: !GlCtx): int = "mac#glXMakeCurrent"
fun glXReleaseCurrent(dpy: !Display): int = "mac#mp_glx_release"
fun glXSwapBuffers(dpy: !Display, drawable: ulint): void = "mac#glXSwapBuffers"
fun glXDestroyContext(dpy: !Display, ctx: GlCtx): void = "mac#glXDestroyContext"
