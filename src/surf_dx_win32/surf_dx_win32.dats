// src/surf_dx_win32/surf_dx_win32.dats
// Direct3D 11 ciziminin Win32 pencere yarisi (yuz: gfx/gfx_win.sats): aygit, baglam ve pencereye bagli takas zinciri. Cizim
// nesnelerini gfx_dx/gpu.sats kurar; acilis yollarinin her biri o ana kadar edindigini birakir (tipte).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
staload "win/win.sats"
staload "win_state.sats"
staload "win_win32/hwnd.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "gfx_state.sats"
staload "surf_state.sats"
staload "gfx_dx/d3d.sats"
staload "gfx_dx/fate_pure.sats"
staload "gfx_dx/gpu.sats"
staload "gfx_dx/frame.sats"
staload "surf_dx_win32/dxgi.sats"

vtypedef Opened = Option_vt(GfxWin)

fn refuse(logio: !LOG_IO | f: DxFault):<!exn,!ref,!wrt> Opened = let
    val () = log_error(logio | dx_line(f))
in
    None_vt()
end

implement gfx_win_config(logio | l) = Some_vt(W32_CFG())

// --- DXGI ureteci: aygit -> DXGI yuzu -> bagdastirici -> uretec ---
// Onceki adim basarisiz: bu adim da.
fn slot_none{d:addr}{k,j:dxkind}{n:int}(pd: !dev_v(d, n) | x: Com(d, k, 0)):<!wrt> Slot(d, j, 0) = let
    val () = slot_free(pd | @{ok = false, x = x})
in
    @{ok = false, x = com_none()}
end

fn adapter_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d)
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkAdapter, b) = let
    var iid: Guid = IID_DXGI
    var x: Com(d, DkDxgi, 0)?
    val at_x = place(addr@x)
    val r = dxgi_of(cio, pd, view@x | d, iid, at_x)
in
    if hr_ok(r) then let
        var y: Com(d, DkAdapter, 0)?
        val at_y = place(addr@y)
        val r = adapter_of(cio, pd, view@y | x, at_y)
        val () = released(com_release(pd | x))
    in
        @{ok = hr_ok(r), x = y}
    end else
        slot_none(pd | x)
end

fn factory_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d)
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkFactory, b) = let
    val @{ok = ok, x = x} = adapter_make(cio, pd | d)
in
    if ok then let
        var iid: Guid = IID_FACTORY
        var y: Com(d, DkFactory, 0)?
        val at_y = place(addr@y)
        val r = factory_of(cio, pd, view@y | x, iid, at_y)
        val () = released(com_release(pd | x))
    in
        @{ok = hr_ok(r), x = y}
    end else
        slot_none(pd | x)
end

fn ignored(r: int):<> void = ()

// Zincir 1 x 1 acilir; ilk karede pencere boyuna gelir (gfx_win_fit). Iki tampon; olcekleme yoktur: pencere goruntuden
// buyukse tasan kisim bos kalir. sRGB donusumu yoktur, alfa yok sayilir.
fn chain_make{d:agz}{l:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, m) | f: !Com(d, DkFactory, 1), d: ptr(d), hwnd: HwndAt(l), s: &ptr? >> ptr(s)
):<!exn,!ref,!wrt> #[s:addr;r,m:int | (r >= 0 && m == n + 1 && s > null) || (r < 0 && m == n)] (option_v(chain_v(s, d, 0, 1, 1), r >= 0) | int(r)) = let
    var q: ChainDesc(1, 1)
    val () = q.Width := 1u
    val () = q.Height := 1u
    val () = q.Format := FMT_RGBA8
    val () = q.Stereo := 0
    val () = q.SampleDesc.Count := 1u
    val () = q.SampleDesc.Quality := 0u
    val () = q.BufferUsage := CHAIN_USAGE
    val () = q.BufferCount := 2u
    val () = q.Scaling := CHAIN_SCALING
    val () = q.SwapEffect := CHAIN_EFFECT
    val () = q.AlphaMode := CHAIN_ALPHA
    val () = q.Flags := 0u
    val (pf | r) = CreateSwapChainForHwnd(cio, pd, view@s | f, d, hwnd, q, the_null_ptr, the_null_ptr, addr@s)
    val () = ignored(MakeWindowAssociation(cio | f, hwnd, NO_ALT_ENTER))
in
    (pf | r)
end

// --- Acilis ---
fn base_drop{d,c:agz}(
    pd: dev_v(d, 1), pc: ctx_v(c, d, 0, 0) | d: ptr(d), c: ptr(c)
):<!wrt> void = let
    prval pd = pd
    val () = released(ctx_release(pd, pc | c))
in
    released(dev_release(pd | d))
end

fn open_kit{d,c,s:agz}(
    logio: !LOG_IO, cio: !WIN_IO(0), pd: dev_v(d, 2), pc: ctx_v(c, d, 0, 0), ps: chain_v(s, d, 0, 1, 1) | d: ptr(d), c: ptr(c), s: ptr(s)
):<!exn,!ref,!wrt> Opened = let
    val r = gpu_build(cio, pd, pc, ps | d, c, s)
in
    case+ r of
    | ~BuiltOk(g) => Some_vt(DX_SURF(g))
    | ~BuiltNot(f) => refuse(logio | f)
end

fn open_chain{d,c:agz}{l:agz}(
    logio: !LOG_IO, cio: !WIN_IO(0), pd: dev_v(d, 1), pc: ctx_v(c, d, 0, 0) | d: ptr(d), c: ptr(c), hwnd: HwndAt(l)
):<!exn,!ref,!wrt> Opened = let
    prval pd = pd
    val @{ok = ok, x = f} = factory_make(cio, pd | d)
in
    if ok then let
        var s: ptr?
        val (pf | r) = chain_make(cio, pd | f, d, hwnd, s)
        val () = released(com_release(pd | f))
    in
        if hr_ok(r) then let
            prval Some_v(ps) = pf
        in
            open_kit(logio, cio, pd, pc, ps | d, c, s)
        end else let
            prval None_v() = pf
            val () = base_drop(pd, pc | d, c)
        in
            refuse(logio | DxNoChain())
        end
    end else let
        val () = slot_free(pd | @{ok = false, x = f})
        val () = base_drop(pd, pc | d, c)
    in
        refuse(logio | DxNoFactory())
    end
end

// Donanim aygiti; en yuksek ozellik duzeyi alinir. Aygit tek iplikten kullanilir.
fn open_device{l:agz}(logio: !LOG_IO, cio: !WIN_IO(0) | hwnd: HwndAt(l)):<!exn,!ref,!wrt> Opened = let
    var levels = @[uint][3](LEVEL_11_0, LEVEL_10_1, LEVEL_10_0)
    var d: ptr?
    val at_d = place(addr@d)
    var c: ptr?
    val at_c = place(addr@c)
    val (pf | r) = D3D11CreateDevice(
        cio, view@d, view@c | the_null_ptr, DRIVER_HARDWARE, the_null_ptr, SINGLE_THREADED, levels, 3u, SDK_VERSION, at_d, the_null_ptr,
        at_c
    )
in
    if hr_ok(r) then let
        prval Some_v(@(pd, pc)) = pf
    in
        open_chain(logio, cio, pd, pc | d, c, hwnd)
    end else let
        prval None_v() = pf
    in
        refuse(logio | DxNoDevice())
    end
end

implement gfx_win_open(logio, cio | l, cfg, id) = let
    val h = id.hwnd
in
    if hwnd_is_open(h) then open_device(logio, cio | h) else refuse(logio | DxNoWindow())
end

// Yuzeyin aygiti ile cizim durumunun bos yeri yer degistirir: bu noktadan sonra tek sahip cizim durumudur.
implement gfx_win_attach(gio | w, g) = let
    val+ @DX_SURF(mine) = w
    val+ @GFX_BOX(gs) = g
    val slot = mine
    val () = mine := gs.gpu
    val () = gs.gpu := slot
    prval () = fold@(g)
    prval () = fold@(w)
in
    gfx_init(gio | g)
end

implement gfx_win_close(logio, cio | l, w) = let
    val+ ~DX_SURF(g) = w
in
    gpu_free(g)
end

// Aygitin gittigi burada, bir kez loglanir: sunma ve cizim islevleri gunluk kaniti tasimaz.
implement gfx_win_fit(mio, gio, cio, logio | c, s, w, h, g) = let
    val fate = gfx_resize(mio, gio | w, h, g)
    val+ @GFX_BOX(gs) = g
    val () =
        if health_news(gs.health) then let
            val () = gs.health := health_told(gs.health)
        in
            log_error(logio | dx_line(DxLost()))
        end
    prval () = fold@(g)
in
    fate
end

implement gfx_win_present(gio, cio | c, w, g) = let
    val+ @GFX_BOX(gs) = g
    val () = frame_present(gio | gs)
    prval () = fold@(g)
in
    ()
end
