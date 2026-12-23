// src/surf_gl_wl/surf_gl_wl.dats
// OpenGL ciziminin Wayland pencere yarisi (yuz: gfx/gfx_win.sats): bilesimcinin bildirdigi ekran kartinda GBM yuzeyi ve EGL baglami.
// Cizim varsayilan cerceveyedir (src/gfx_gl degismez); biten kare dma-buf olarak bilesimciye verilir. Birakma sirasi ve kare
// sirasi tiptedir (surf_gl_wl/gbm.sats): acilis yollarinin her biri o ana kadar edindigini ters sirada birakir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/text_io.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
staload "win/win.sats"
staload "win_wl/posix.sats"
staload "win_wl/sock.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_wl/link_pure.sats"
staload "win_wl/pump.sats"
staload "win_wl/frame_link.sats"
staload "win_state.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "surf_state.sats"
staload "surf_gl_wl/gbm.sats"
staload "surf_gl_wl/egl.sats"
staload "surf_gl_wl/gpu_line_pure.sats"

vtypedef Mods = arrayptr(ulint, MOD_N)
vtypedef Opened = Option_vt(GfxWin)

fn ignored(r: int):<> void = ()
fn ignored_egl(r: uint):<> void = ()

fn refuse(logio: !LOG_IO | f: GpuFault):<!exn,!ref,!wrt> Opened = let
    val () = log_error(logio | gpu_line(f))
in
    None_vt()
end

implement gfx_win_config(logio | l) = Some_vt(WL_CFG())

// --- Kare yerleri ---
fn frame_none{s:addr}():<> FrameAt(s, 0) = @(None_v() | 0, the_null_ptr)

fn frame_free{s:addr}{n:int}(f: &FrameAt(s, n)):<!wrt> bool(n == 0) = let
    val @(pf | n, b) = f
    val () = f := @(pf | n, b)
in
    n = 0
end

// Yerdeki kare yuzeye doner.
fn frame_back{s,l:agz}{k,n:int | 0 <= n; n <= 1}(
    cio: !WIN_IO(0), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, k - n, 1) | s: ptr(s), f: FrameAt(s, n)
):<!exn,!ref,!wrt> void = let
    val @(pf | n, b) = f
in
    if gbm_yes(n) then let
        prval Some_v(pb) = pf
    in
        gbm_surface_release_buffer(cio, ps, pb | s, b)
    end else let
        prval None_v() = pf
    in
    end
end

// --- Yuzey ---
// Yuzey dogduysa aygitta ve ekranda birer bagli kaynak fazladir.
stadef grown(ok:bool, n:int, m:int) = (ok && m == n + 1) || (~ok && m == n)
// Yeni yuzey yururlukteki (w) degildir. Sonuc cagiranin yerine yazilir (opt): kare adiminda kutu istenmez.
viewtypedef Fresh(l:addr, p:addr, w:addr) = [e:agz | e != w] Screen(l, p, e)

// Listeli duzende surucu listeden birini secer; yoksa duzeni surucu bilir.
fn gsurf_make{l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, m) | d: ptr(l), z: Size, mods: !Mods, count: natLte(MOD_N)
):<!exn,!ref,!wrt> #[s:agez;m:int | born(s, n, m)] (option_v(gsurf_v(s, l, 0, 0), s > null) | ptr(s)) =
    if gbm_yes(count) then let
        val a = ptrcast(mods)
        prval pa = arrayptr_takeout(mods)
        val r = gbm_surface_create_with_modifiers2(
            cio, pd | d, size_word(z.w), size_word(z.h), GBM_XRGB8888, !a, g1int2uint_int_uint(count), GBM_RENDERING
        )
        prval () = arrayptr_addback(pa | mods)
    in
        r
    end else
        gbm_surface_create(cio, pd | d, size_word(z.w), size_word(z.h), GBM_XRGB8888, GBM_RENDERING)

fn screen_make{l,p:agz}{w:addr}{i,n,k:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, m), pp: !dpy_v(p, l, k, w) >> dpy_v(p, l, j, w) |
    d: ptr(l), p: ptr(p), cfg: EglConfig, z: Size, mods: !Mods, count: natLte(MOD_N), y: &Fresh(l, p, w)? >> opt(Fresh(l, p, w), ok)
):<!exn,!ref,!wrt> #[ok:bool;m,j:int | grown(ok, n, m); grown(ok, k, j)] bool(ok) = let
    val (pf | s) = gsurf_make(cio, pd | d, z, mods, count)
in
    if ptr_isnot_null(s) then let
        prval Some_v(ps) = pf
        val (pe | e) = eglCreatePlatformWindowSurface(cio, pp, ps | p, cfg, s, the_null_ptr)
    in
        if ptr_isnot_null(e) then let
            prval Some_v(pe) = pe
            val () = y := @(ps, pe | s, e, frame_none(), frame_none(), frame_none())
            prval () = opt_some{Fresh(l, p, w)}(y)
        in
            true
        end else let
            prval None_v() = pe
            val () = gbm_surface_destroy(cio, pd, ps | s)
            prval () = opt_none{Fresh(l, p, w)}(y)
        in
            false
        end
    end else let
        prval None_v() = pf
        prval () = opt_none{Fresh(l, p, w)}(y)
    in
        false
    end
end

fn screen_free{l,p,e:agz}{w:addr | e != w}{i,n,k:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, n - 1), pp: !dpy_v(p, l, k, w) >> dpy_v(p, l, k - 1, w) | p: ptr(p), x: Screen(l, p, e)
):<!exn,!ref,!wrt> void = let
    val @(ps, pe | s, e, f0, f1, f2) = x
    val () = frame_back(cio, ps | s, f0)
    val () = frame_back(cio, ps | s, f1)
    val () = frame_back(cio, ps | s, f2)
    val () = ignored_egl(eglDestroySurface(cio, pp, ps, pe | p, e))
in
    gbm_surface_destroy(cio, pd, ps | s)
end

// --- Acilis ---
// Aygitin dosyasi: cekirdek, numaranin (birincil ya da cizim dugumu olabilir) ait oldugu kartin cizim dugumunu sysfs'te adiyla
// gosterir; ayni adla /dev/dri'den acilir. Cizim dugumleri 128..191 numaralarindadir.
#define PATH_CAP 96
#define NODE_FIRST 128
#define NODE_END 192
fn open_node(cio: !WIN_IO(0) | t: !Text(PATH_CAP), k: int):<!exn,!ref,!wrt> FdSlot = let
    val fit = mp_snprintf_i(t, PATH_CAP, "/dev/dri/renderD%d", k)
in
    c_open(cio | t, NODE_FLAGS)
end

fun find_node{k:nat | k <= NODE_END} .<NODE_END - k>. (
    cio: !WIN_IO(0) | t: !Text(PATH_CAP), major: double, minor: double, k: int(k)
):<!exn,!ref,!wrt> FdSlot =
    if k < NODE_END then let
        val fit = mp_snprintf_fff(t, PATH_CAP, "/sys/dev/char/%.0f:%.0f/device/drm/renderD%.0f", major, minor, word_double(g1int2uint_int_uint(k)))
        val f = c_open(cio | t, DIR_FLAGS)
    in
        if fd_ok(f) then let
            val () = ignored(c_close(f))
        in
            open_node(cio | t, k)
        end else let
            val () = if fd_none(f) then () else ()
        in
            find_node(cio | t, major, minor, k + 1)
        end
    end else
        fd_absent(~1)

fn open_card(cio: !WIN_IO(0) | g: GpuRec):<!exn,!ref,!wrt> FdSlot = let
    val t = text_new(PATH_CAP)
    val f = find_node(cio | t, word_double(dev_major(g.dhi, g.dlo)), word_double(dev_minor(g.dhi, g.dlo)), NODE_FIRST)
    val () = text_free(t)
in
    f
end

// Bilesimcinin kabul ettigi ve aygitin tek duzlemle ayirabildigi duzenler listeye yazilir. Olcu: n - j.
fun mods_fill{l:agz}{i,m:int}{n,j,c:nat | c <= j; j <= n; n <= MOD_N} .<n - j>. (
    cio: !WIN_IO(0), pd: !dev_v(l, i, m) | d: ptr(l), k: !WinLink, a: !Mods, n: int(n), j: int(j), c: int(c)
):<!exn,!ref,!wrt> natLte(MOD_N) =
    if j < n then let
        val e = link_mod(k, j)
        val v = mod_join(e.hi, e.lo)
    in
        if mod_fits(e, gbm_device_get_format_modifier_plane_count(cio, pd | d, GBM_XRGB8888, v)) then let
            val () = a[c] := v
        in
            mods_fill(cio, pd | d, k, a, n, j + 1, c + 1)
        end else
            mods_fill(cio, pd | d, k, a, n, j + 1, c)
    end else
        c

// Listede ortak duzen yoksa: bilesimci duzeni surucuye birakmayi kabul ediyor mu.
fun layout_rest{n,j:nat | j <= n; n <= MOD_N} .<n - j>. (k: !WinLink, n: int(n), j: int(j)):<> Layout =
    if j < n then (if mod_vague(link_mod(k, j)) then LayoutDriver() else layout_rest(k, n, j + 1)) else LayoutNone()

// EGL bicimleri arasinda tampon bicimi XRGB8888 olan ilki. Olcu: n - j.
fun config_pick{p:agz}{l,w:addr}{m:int}{n,j:nat | j <= n; n <= CONFIGS_N} .<n - j>. (
    cio: !WIN_IO(0), pp: !dpy_v(p, l, m, w) | p: ptr(p), cs: &(@[EglConfig][CONFIGS_N]), n: int(n), j: int(j)
):<!exn,!ref,!wrt> EglConfig =
    if j < n then let
        var v: int = 0
        val c = cs.[j]
        val got = eglGetConfigAttrib(cio, pp | p, c, EGL_NATIVE_VISUAL_ID, v)
    in
        if is_visual(got, v, VISUAL_XRGB8888) then c else config_pick(cio, pp | p, cs, n, j + 1)
    end else
        the_null_ptr

fn config_find{p:agz}{l,w:addr}{m:int}(cio: !WIN_IO(0), pp: !dpy_v(p, l, m, w) | p: ptr(p)):<!exn,!ref,!wrt> EglConfig = let
    var att = @[int][CONFIG_ATTRS](
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_NONE
    )
    var cs: @[EglConfig][CONFIGS_N]
    val () = array_initize_elt<EglConfig>(cs, i2sz(CONFIGS_N), the_null_ptr)
    var n: Int = 0
    val ok = eglChooseConfig(cio, pp | p, att, cs, CONFIGS_N, n)
in
    if egl_ok(ok) then config_pick(cio, pp | p, cs, count_in(n, CONFIGS_N), 0) else the_null_ptr
end

// Kapanis zinciri: her adim bir oncekinin kaynagini tuketir.
fn close_device{i:nat}{l:agz}(cio: !WIN_IO(0), pd: dev_v(l, i, 0) | f: FdLent(i), d: ptr(l)):<!exn,!ref,!wrt> void = let
    val (pb | ()) = gbm_device_destroy(cio, pd | d)
in
    ignored(c_close_lent(pb | f))
end

fn close_display{i:nat}{l,p:agz}(
    cio: !WIN_IO(0), pd: dev_v(l, i, 1), pp: dpy_v(p, l, 0, null) | f: FdLent(i), d: ptr(l), p: ptr(p)
):<!exn,!ref,!wrt> void = let
    prval pd = pd
    val () = ignored_egl(eglTerminate(cio, pd, pp | p))
in
    close_device(cio, pd | f, d)
end

fn close_context{i:nat}{l,p,c:agz}(
    cio: !WIN_IO(0), pd: dev_v(l, i, 1), pp: dpy_v(p, l, 1, null), pc: ctx_v(c, p) | f: FdLent(i), d: ptr(l), p: ptr(p), c: ptr(c)
):<!exn,!ref,!wrt> void = let
    prval pp = pp
    val () = ignored_egl(eglDestroyContext(cio, pp, pc | p, c))
in
    close_display(cio, pd, pp | f, d, p)
end

fn screen_open{l,p:agz}{w:addr}{i,n,k:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, m), pp: !dpy_v(p, l, k, w) >> dpy_v(p, l, j, w) |
    d: ptr(l), p: ptr(p), cfg: EglConfig, z: Size, mods: !Mods, count: natLte(MOD_N), how: Layout,
    y: &Fresh(l, p, w)? >> opt(Fresh(l, p, w), ok)
):<!exn,!ref,!wrt> #[ok:bool;m,j:int | grown(ok, n, m); grown(ok, k, j)] bool(ok) =
    case+ how of
    | LayoutListed() => screen_make(cio, pd, pp | d, p, cfg, z, mods, count, y)
    | LayoutDriver() => screen_make(cio, pd, pp | d, p, cfg, z, mods, 0, y)
    | LayoutNone() => let
            prval () = opt_none{Fresh(l, p, w)}(y)
        in
            false
        end

// Yuzey yururluge girer; ok = false: onceki yururlukte kalir.
fn screen_current{l,p,c,e:agz}{w:addr}{n:int}(
    cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) >> dpy_v(p, l, n, v), pc: !ctx_v(c, p) | p: ptr(p), c: ptr(c), x: Screen(l, p, e)
):<!exn,!ref,!wrt> #[ok:bool;v:addr | (ok && v == e) || (~ok && v == w)] @(Screen(l, p, e), bool(ok)) = let
    val @(ps, pe | s, e, f0, f1, f2) = x
    val r = eglMakeCurrent(cio, pp, pe, pc | p, e, e, c)
in
    @(@(ps, pe | s, e, f0, f1, f2), egl_ok(r))
end

fn open_screen{i:nat}{l,p,c:agz}(
    logio: !LOG_IO, cio: !WIN_IO(0), pd: dev_v(l, i, 1), pp: dpy_v(p, l, 1, null), pc: ctx_v(c, p) |
    f: FdLent(i), d: ptr(l), p: ptr(p), c: ptr(c), cfg: EglConfig, k: !WinLink
):<!exn,!ref,!wrt> Opened = let
    prval pd = pd
    prval pp = pp
    prval pc = pc
    val g = link_gpu(k)
    val z = link_size(k)
    val mods = arrayptr_make_elt<ulint>(i2sz(MOD_N), 0UL)
    val n = mods_fill(cio, pd | d, k, mods, g.n, 0, 0)
    var y: Fresh(l, p, null)?
in
    if screen_open(cio, pd, pp | d, p, cfg, z, mods, n, layout_of(n, layout_rest(k, g.n, 0)), y) then let
        prval () = opt_unsome(y)
        val y0 = y
        val @(x, ok) = screen_current(cio, pp, pc | p, c, y0)
    in
        if ok then
            Some_vt(GL_SURF(
                @(@(pd, pp, pc | f, d, p, c), x),
                @{size = z, config = cfg, count = n, fit = FitSame(), sent = FrameShown(), told = FrameShown()},
                mods
            ))
        else let
            val () = screen_free(cio, pd, pp | p, x)
            val () = arrayptr_free(mods)
            val () = close_context(cio, pd, pp, pc | f, d, p, c)
        in
            refuse(logio | GpuNoSurface())
        end
    end else let
        prval () = opt_unnone(y)
        val () = arrayptr_free(mods)
        val () = close_context(cio, pd, pp, pc | f, d, p, c)
    in
        refuse(logio | GpuNoSurface())
    end
end

fn open_context{i:nat}{l,p:agz}(
    logio: !LOG_IO, cio: !WIN_IO(0), pd: dev_v(l, i, 1), pp: dpy_v(p, l, 0, null) | f: FdLent(i), d: ptr(l), p: ptr(p), k: !WinLink
):<!exn,!ref,!wrt> Opened = let
    prval pp = pp
    val cfg = config_find(cio, pp | p)
    val (pf | c) = eglCreateContext(cio, pp | p, cfg, the_null_ptr, the_null_ptr)
in
    if ptr_isnot_null(c) then let
        prval Some_v(pc) = pf
    in
        open_screen(logio, cio, pd, pp, pc | f, d, p, c, cfg, k)
    end else let
        prval None_v() = pf
        val () = close_display(cio, pd, pp | f, d, p)
    in
        refuse(logio | GpuNoConfig())
    end
end

fn egl_ready{p:agz}{l,w:addr}{n:int}(cio: !WIN_IO(0), pp: !dpy_v(p, l, n, w) | p: ptr(p)):<!exn,!ref,!wrt> bool =
    if egl_ok(eglInitialize(cio, pp | p, the_null_ptr, the_null_ptr)) then egl_ok(eglBindAPI(cio | EGL_OPENGL_API)) else false

fn open_display{i:nat}{l:agz}(
    logio: !LOG_IO, cio: !WIN_IO(0), pd: dev_v(l, i, 0) | f: FdLent(i), d: ptr(l), k: !WinLink
):<!exn,!ref,!wrt> Opened = let
    prval pd = pd
    val (pf | p) = eglGetPlatformDisplay(cio, pd | EGL_PLATFORM_GBM, d, the_null_ptr)
in
    if ptr_isnot_null(p) then let
        prval Some_v(pp) = pf
    in
        if egl_ready(cio, pp | p) then
            open_context(logio, cio, pd, pp | f, d, p, k)
        else let
            val () = close_display(cio, pd, pp | f, d, p)
        in
            refuse(logio | GpuNoEgl())
        end
    end else let
        prval None_v() = pf
        val () = close_device(cio, pd | f, d)
    in
        refuse(logio | GpuNoEgl())
    end
end

fn open_device{i:nat}(logio: !LOG_IO, cio: !WIN_IO(0) | f0: FdAt(i), k: !WinLink):<!exn,!ref,!wrt> Opened = let
    val f = f0
    val (pd | d) = gbm_create_device(cio | f)
in
    if ptr_isnot_null(d) then
        open_display(logio, cio, pd | f, d, k)
    else let
        val (pb | gone) = dev_drop_null(pd | d)
        val () = if gone then () else ()
        val () = ignored(c_close_lent(pb | f))
    in
        refuse(logio | GpuNoDevice())
    end
end

fn open_gpu(logio: !LOG_IO, cio: !WIN_IO(0) | k: !WinLink):<!exn,!ref,!wrt> Opened = let
    val g = link_gpu(k)
in
    if g.known then let
        val f = open_card(cio | g)
    in
        if fd_ok(f) then
            open_device(logio, cio | f, k)
        else let
            val () = if fd_none(f) then () else ()
        in
            refuse(logio | GpuNoDevice())
        end
    end else
        refuse(logio | GpuNoFeedback())
end

implement gfx_win_open(logio, cio | l, cfg, id) =
    if link_gpu_ask(l) then
        (if link_settle(logio, cio | l, GoalGpu()) then open_gpu(logio, cio | l) else refuse(logio | GpuNoFeedback()))
    else
        refuse(logio | GpuNoDmabuf())

// Yuzey ancak yururlukten kalkinca yikilabilir (egl.sats). Kareler her durumda yuzeye doner.
implement gfx_win_close(logio, cio | l, w) = let
    val+ ~GL_SURF(@(k, x), _, mods) = w
    val () = arrayptr_free(mods)
    val @(pd, pp, pc | f, d, p, c) = k
    val r = eglMakeCurrentNone(cio, pp | p, the_null_ptr, the_null_ptr, the_null_ptr)
in
    if egl_ok(r) then let
        val () = screen_free(cio, pd, pp | p, x)
    in
        close_context(cio, pd, pp, pc | f, d, p, c)
    end else let
        val @(ps, pe | s, e, f0, f1, f2) = x
        val () = frame_back(cio, ps | s, f0)
        val () = frame_back(cio, ps | s, f1)
        val () = frame_back(cio, ps | s, f2)
        val () = if gpu_abandon(pd, pp, pc, ps, pe | p) then () else ()
    in
        ignored(fd_keep(f))
    end
end

// --- Boyut ---
// Yeni yuzey once acilir ve yururluge girer, eskisi ancak sonra birakilir: acilamazsa eski yuzey ve goruntu kalir.
fn screen_resize{l,p,c,e:agz}{i:nat}(
    cio: !WIN_IO(0) | k: Card(i, l, p, c, e), x: Screen(l, p, e), o: CardInfo, mods: !Mods, z: Size
):<!exn,!ref,!wrt> @(Gpu, FitFate) = let
    val @(pd, pp, pc | f, d, p, c) = k
    var y: Fresh(l, p, e)?
in
    if screen_make(cio, pd, pp | d, p, o.config, z, mods, o.count, y) then let
        prval () = opt_unsome(y)
        val y0 = y
        val @(y1, ok) = screen_current(cio, pp, pc | p, c, y0)
    in
        if ok then let
            val () = screen_free(cio, pd, pp | p, x)
        in
            @(@(@(pd, pp, pc | f, d, p, c), y1), FitNew())
        end else let
            val () = screen_free(cio, pd, pp | p, y1)
        in
            @(@(@(pd, pp, pc | f, d, p, c), x), FitShort())
        end
    end else let
        prval () = opt_unnone(y)
    in
        @(@(@(pd, pp, pc | f, d, p, c), x), FitShort())
    end
end

fn gpu_fit(cio: !WIN_IO(0) | u: Gpu, o: CardInfo, mods: !Mods, z: Size):<!exn,!ref,!wrt> @(Gpu, FitFate) =
    if size_eq(o.size, z) then
        @(u, FitSame())
    else let
        val @(k, x) = u
    in
        screen_resize(cio | k, x, o, mods, z)
    end

fun drop_all{k:nat | k <= BUF_N} .<BUF_N - k>. (c: !WinConn, k: int(k)):<!wrt> void =
    if k < BUF_N then let
        val () = link_drop(c, k)
    in
        drop_all(c, k + 1)
    end else
        ()

// Kopan baglantinin son karesi ayrica bildirilmez (nedeni pump.dats yazdi).
fn tell_frame(logio: !LOG_IO | c: !WinConn, o: &CardInfo):<!exn,!ref,!wrt> void =
    if link_live(c) then let
        val () = if frame_news(o.told, o.sent) then log_error(logio | gpu_line(GpuFrame())) else ()
    in
        o.told := o.sent
    end else
        ()

implement gfx_win_attach(gio | w, g) = gfx_init(gio | g)

implement gfx_win_fit(mio, gio, cio, logio | c, s, w, h, g) = let
    val fate = gfx_resize(mio, gio | w, h, g)
    val z = @{w = extent_of(w), h = extent_of(h)}: Size
    val+ @GL_SURF(u, o, mods) = s
    val () = tell_frame(logio | c, o)
    val @(v, fit) = gpu_fit(cio | u, o, mods, z)
    val () = u := v
    val () = if fit_news(o.fit, fit) then log_error(logio | gpu_line(GpuResize())) else ()
    val () = o.fit := fit
    val () =
        case+ fit of
        | FitSame() => ()
        | FitNew() => (o.size := z; drop_all(c, 0))
        | FitShort() => ()
    prval () = fold@(s)
in
    fate
end

// --- Sunma ---
// Bilesimcinin biraktigi (ya da hic gonderilemeyen) karenin tamponu yok edilir ve kare yuzeye doner.
fn frame_reclaim{s,l:agz}{k,n:int | 0 <= n; n <= 1}(
    cio: !WIN_IO(0), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, k - n + m, 1) | c: !WinConn, s: ptr(s), f: FrameAt(s, n), j: Slot
):<!exn,!ref,!wrt> #[m:nat | m <= n] FrameAt(s, m) =
    if link_busy(c, j) then
        f
    else let
        val () = link_drop(c, j)
        val () = frame_back(cio, ps | s, f)
    in
        frame_none()
    end

// Cizilen kare yuzeyden alinir: izin -> cizimin bitmesi -> takas -> takasin bitmesi -> kilit (egl.sats). fate: bos tampon yoktu (FrameHeld) ya da kare alinamadi (FrameLost).
fn frame_take{s,l,e,p:agz}{k,n:int}(
    gio: !GFX_IO, cio: !WIN_IO(0), pp: !dpy_v(p, l, n, e), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, k + m, 1), pe: !esurf_v(e, s, p) |
    p: ptr(p), s: ptr(s), e: ptr(e), fate: &FrameFate
):<!exn,!ref,!wrt> #[m:nat | m <= 1] FrameAt(s, m) = let
    val (pw | r) = gbm_surface_has_free_buffers(cio, ps | s)
in
    if gbm_yes(r) then let
        prval Some_v(pw) = pw
        val (pd | ()) = gl_drawn(gio | )
        val (pf | t) = eglSwapBuffers(cio, pp, pe, pw, pd | p, e)
    in
        if egl_ok(t) then let
            prval Some_v(pf) = pf
            val (pf | ()) = gl_ready(gio, pf | )
            val (pb | b) = gbm_surface_lock_front_buffer(cio, ps, pf | s)
        in
            if ptr_isnot_null(b) then @(pb | 1, b) else let
                prval None_v() = pb
                val () = fate := FrameLost()
            in
                frame_none()
            end
        end else let
            prval None_v() = pf
            val () = fate := FrameLost()
        in
            frame_none()
        end
    end else let
        prval None_v() = pw
    in
        frame_none()
    end
end

// Kare bilesimciye verilir. false: disa verilemedi (cok duzlemli, tanitici alinamadi) ya da gonderilemedi.
fn frame_send{b:agz}{s:addr}{j:nat}(
    cio: !WIN_IO(0), pb: !bo_v(b, s) | c: !WinConn, b: ptr(b), g: !FdAt(j), k: Slot, o: CardInfo
):<!exn,!ref,!wrt> bool = let
    val m = mod_said(o.count, gbm_bo_get_modifier(pb | b))
    val desc = @{
        size = o.size, stride = gbm_bo_get_stride(pb | b), offset = gbm_bo_get_offset(pb | b, 0), hi = m.hi, lo = m.lo
    }: DmaBuf
in
    if link_dma(cio | c, k, g, desc) then link_commit(cio | c, k, o.size, dmg_all(o.size), dmg_none()) else false
end

fn frame_show{s:addr}(cio: !WIN_IO(0) | c: !WinConn, f: &FrameAt(s, 1), k: Slot, o: CardInfo):<!exn,!ref,!wrt> bool = let
    val @(pf | n, b) = f
    prval Some_v(pb) = pf
    val g = gbm_bo_get_fd(cio, pb | b)
    val planes = gbm_bo_get_plane_count(pb | b)
    val ok = (if fd_ok(g) then (if one_plane(planes) then frame_send(cio, pb | c, b, g, k, o) else false) else false): bool
    val () = fd_drop(g)
    val () = f := @(Some_v(pb) | n, b)
in
    ok
end

// Bos yere (j) yeni kare.
fn frame_turn{s,l,e,p:agz}{k,n:int}(
    gio: !GFX_IO, cio: !WIN_IO(0), pp: !dpy_v(p, l, n, e), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, k + m, 1), pe: !esurf_v(e, s, p) |
    c: !WinConn, p: ptr(p), s: ptr(s), e: ptr(e), f: &FrameAt(s, 0) >> FrameAt(s, m), j: Slot, o: CardInfo
):<!exn,!ref,!wrt> #[m:nat | m <= 1] FrameFate = let
    var fate: FrameFate = FrameHeld()
    val y = frame_take(gio, cio, pp, ps, pe | p, s, e, fate)
    val @(pf | n, b) = y
    val @(p0 | _, _) = f
    prval None_v() = p0
in
    if gbm_yes(n) then let
        var y = @(pf | n, b)
        val sent = frame_show(cio | c, y, j, o)
        val () = f := y
    in
        if sent then FrameShown() else FrameLost()
    end else let
        val () = f := @(pf | n, b)
    in
        fate
    end
end

// Bosalan yerler geri alinir ve ilk bos yerden kare gonderilir; ucu de bilesimcideyse kare atlanir (sonraki kare yeniden cizer).
fn screen_present{l,p,e:agz}{n:int}(
    gio: !GFX_IO, cio: !WIN_IO(0), pp: !dpy_v(p, l, n, e) | c: !WinConn, p: ptr(p), x: Screen(l, p, e), o: CardInfo
):<!exn,!ref,!wrt> @(Screen(l, p, e), FrameFate) = let
    val @(ps, pe | s, e, a, b, d) = x
    var a = frame_reclaim(cio, ps | c, s, a, 0)
    var b = frame_reclaim(cio, ps | c, s, b, 1)
    var d = frame_reclaim(cio, ps | c, s, d, 2)
in
    if frame_free(a) then let
        val r = frame_turn(gio, cio, pp, ps, pe | c, p, s, e, a, 0, o)
    in
        @(@(ps, pe | s, e, a, b, d), r)
    end else if frame_free(b) then let
        val r = frame_turn(gio, cio, pp, ps, pe | c, p, s, e, b, 1, o)
    in
        @(@(ps, pe | s, e, a, b, d), r)
    end else if frame_free(d) then let
        val r = frame_turn(gio, cio, pp, ps, pe | c, p, s, e, d, 2, o)
    in
        @(@(ps, pe | s, e, a, b, d), r)
    end else
        @(@(ps, pe | s, e, a, b, d), FrameHeld())
end

implement gfx_win_present(gio, cio | c, w, g) = let
    val+ @GL_SURF(u, o, mods) = w
    val @(k, x) = u
    val @(pd, pp, pc | f, d, p, cx) = k
    val @(x, r) = screen_present(gio, cio, pp | c, p, x, o)
    val () = o.sent := frame_after(o.sent, r)
    val () = u := @(@(pd, pp, pc | f, d, p, cx), x)
    prval () = fold@(w)
in
end
