// src/surf_gl_wl/egl.sats
// EGL sinir yuzu: `egl*` bildirimleri ve EGL_* sabitleri YALNIZ burada. Gorunumler gbm.sats ile ayni duzendedir:
//   dpy_v(p, l, n, w) l GBM aygitinin EGL ekrani; n: ondan acilmis baglam + pencere yuzeyi; w: yururlukteki yuzey (null: yok)
//   ctx_v(c, p)       GL baglami
//   esurf_v(e, s, p)  s GBM yuzeyinin EGL yuzeyi
// Yururlukteki yuzeyi yikmak EGL'de ERTELENIR (EGL 1.5, 3.5.5): altindaki GBM yuzeyi o an birakilsaydi surucu birakilmis bellege
// yazardi. Bu yuzden yikma e != w ister (tests/negative/gl_destroy_current.dats).
// EGLBoolean donusler: 0 basarisiz (EGL_FALSE).
staload "sys/capability.sats"
staload "gfx/gfx.sats"
staload "surf_gl_wl/gbm.sats"

macdef EGL_PLATFORM_GBM = $extval(uint, "EGL_PLATFORM_GBM_KHR")
macdef EGL_OPENGL_API = $extval(uint, "EGL_OPENGL_API")
macdef EGL_SURFACE_TYPE = $extval(int, "EGL_SURFACE_TYPE")
macdef EGL_WINDOW_BIT = $extval(int, "EGL_WINDOW_BIT")
macdef EGL_RENDERABLE_TYPE = $extval(int, "EGL_RENDERABLE_TYPE")
macdef EGL_OPENGL_BIT = $extval(int, "EGL_OPENGL_BIT")
macdef EGL_RED_SIZE = $extval(int, "EGL_RED_SIZE")
macdef EGL_GREEN_SIZE = $extval(int, "EGL_GREEN_SIZE")
macdef EGL_BLUE_SIZE = $extval(int, "EGL_BLUE_SIZE")
macdef EGL_NATIVE_VISUAL_ID = $extval(int, "EGL_NATIVE_VISUAL_ID")
macdef EGL_NONE = $extval(int, "EGL_NONE")
// Aranan pencere bicimi, EGLint olarak.
macdef VISUAL_XRGB8888 = $extval(int, "GBM_FORMAT_XRGB8888")

typedef EglBool = [r:nat] uint(r)

absview dpy_v(p:addr, l:addr, n:int, w:addr)
absview ctx_v(c:addr, p:addr)
absview esurf_v(e:addr, s:addr, p:addr)

fun eglGetPlatformDisplay{l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, m) | platform: uint, d: ptr(l), attrib: ptr(null)
):<!exn,!ref,!wrt> #[p:agez;m:int | born(p, n, m)] (option_v(dpy_v(p, l, 0, null), p > null) | ptr(p)) = "mac#eglGetPlatformDisplay"
fun eglInitialize{p:agz}{l,w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) | p: ptr(p), major: ptr(null), minor: ptr(null)
):<!exn,!ref,!wrt> EglBool = "mac#eglInitialize"
// Ekrandan acilmis her sey once birakilmistir (n = 0).
fun eglTerminate{p,l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, n - 1), pp: dpy_v(p, l, 0, null) | p: ptr(p)
):<!exn,!ref,!wrt> EglBool = "mac#eglTerminate"
fun eglBindAPI(cio: !WIN_IO(0) | api: uint):<!exn,!ref,!wrt> EglBool = "mac#eglBindAPI"

// Bicim tutamaci duz bir adrestir (ekranla birlikte gecerlidir; sahiplik tasimaz).
typedef EglConfig = ptr
#define CONFIGS_N 128
#define CONFIG_ATTRS 11
fun eglChooseConfig{p:agz}{l,w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) | p: ptr(p), attrib: &(@[int][CONFIG_ATTRS]), configs: &(@[EglConfig][CONFIGS_N]), size: int(CONFIGS_N), num: &Int
):<!exn,!ref,!wrt> EglBool = "mac#eglChooseConfig"
fun eglGetConfigAttrib{p:agz}{l,w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) | p: ptr(p), config: EglConfig, attribute: int, value: &int
):<!exn,!ref,!wrt> EglBool = "mac#eglGetConfigAttrib"

fun eglCreateContext{p:agz}{l,w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) >> dpy_v(p, l, m, w) | p: ptr(p), config: EglConfig, share: ptr(null), attrib: ptr(null)
):<!exn,!ref,!wrt> #[c:agez;m:int | born(c, n, m)] (option_v(ctx_v(c, p), c > null) | ptr(c)) = "mac#eglCreateContext"
fun eglDestroyContext{p,c:agz}{l:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, null) >> dpy_v(p, l, n - 1, null), pc: ctx_v(c, p) | p: ptr(p), c: ptr(c)
):<!exn,!ref,!wrt> EglBool = "mac#eglDestroyContext"

fun eglCreatePlatformWindowSurface{p,s:agz}{l,w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) >> dpy_v(p, l, m, w), ps: !gsurf_v(s, l, 0, 0) >> gsurf_v(s, l, 0, a) |
    p: ptr(p), config: EglConfig, window: ptr(s), attrib: ptr(null)
):<!exn,!ref,!wrt> #[e:agez;m,a:int | born(e, n, m); born(e, 0, a); e <= null || e != w] (option_v(esurf_v(e, s, p), e > null) | ptr(e))
    = "mac#eglCreatePlatformWindowSurface"
fun eglDestroySurface{p,s,e:agz}{l,w:addr | e != w}{n,k:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) >> dpy_v(p, l, n - 1, w), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, k, 0), pe: esurf_v(e, s, p) |
    p: ptr(p), e: ptr(e)
):<!exn,!ref,!wrt> EglBool = "mac#eglDestroySurface"
// Basarisizsa onceki baglam ve yuzey yururlukte kalir (EGL 1.5, 3.7.3).
fun eglMakeCurrent{p,s,e,c:agz}{l,w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) >> dpy_v(p, l, n, v), pe: !esurf_v(e, s, p), pc: !ctx_v(c, p) | p: ptr(p), draw: ptr(e), read: ptr(e), c: ptr(c)
):<!exn,!ref,!wrt> #[r:nat;v:addr | (r > 0 && v == e) || (r == 0 && v == w)] uint(r) = "mac#eglMakeCurrent"
fun eglMakeCurrentNone{p:agz}{l,w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) >> dpy_v(p, l, n, v) | p: ptr(p), draw: ptr(null), read: ptr(null), c: ptr(null)
):<!exn,!ref,!wrt> #[r:nat;v:addr | (r > 0 && v == null) || (r == 0 && v == w)] uint(r) = "mac#eglMakeCurrent"
// Verilmis butun GL komutlari bitene dek bekler. Takastan ONCE sarttir: NVIDIA surucusu beklenmemis son komutlari kareye hic yazmaz
// (olcum: 40 karenin 40'inda son dortgenler eksik). Takastan SONRA sarttir: surucu takasta kendi isini (sikistirma acma) ekleyebilir ve
// dma-buf'a bekleme isareti koyacagina guvenilmez.
absview drawn_v
fun gl_drawn(gio: !GFX_IO | ):<!exn,!ref,!wrt> (drawn_v | void) = "mac#glFinish"
fun gl_ready{s:addr}(gio: !GFX_IO, pf: front_v(s) | ):<!exn,!ref,!wrt> (ready_v(s) | void) = "mac#glFinish"

// Baglam birakilamadiysa (EGL hatasi) hicbiri yikilamaz: kaynaklar surec bitene dek acik kalir. Birakma cagrisi yapilmaz, yalniz haklar tuketilir.
fun gpu_abandon{p,s,e,l,c:addr}{i,n,m:int}(
    pd: dev_v(l, i, n), pp: dpy_v(p, l, m, e), pc: ctx_v(c, p), ps: gsurf_v(s, l, 0, 1), pe: esurf_v(e, s, p) | p: ptr(p)
):<> bool(p > null) = "mac#atspre_ptr_isnot_null"
fun eglSwapBuffers{p,s,e:agz}{l:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, e), pe: !esurf_v(e, s, p), pw: swap_v(s), pd: drawn_v | p: ptr(p), e: ptr(e)
):<!exn,!ref,!wrt> [r:nat] (option_v(front_v(s), r > 0) | uint(r)) = "mac#eglSwapBuffers"
