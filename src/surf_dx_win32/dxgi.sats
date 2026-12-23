// src/surf_dx_win32/dxgi.sats
// DXGI sinir yuzu: takas zincirini pencereye kuran cagrilar; bu dizinin TEK C yuzu. Ara nesneler aygitin bagli nesneleridir
// (gfx_dx/d3d.sats Com): zincir kurulunca birakilir, birakilmadan aygit kapanmaz. HWND yalniz burada kullanilir.
staload "sys/capability.sats"
staload "win_win32/hwnd.sats"
staload "gfx_dx/d3d.sats"

macdef CHAIN_USAGE = $extval(uint, "DXGI_USAGE_RENDER_TARGET_OUTPUT")
macdef CHAIN_SCALING = $extval(uint, "DXGI_SCALING_NONE")
macdef CHAIN_EFFECT = $extval(uint, "DXGI_SWAP_EFFECT_FLIP_DISCARD")
macdef CHAIN_ALPHA = $extval(uint, "DXGI_ALPHA_MODE_IGNORE")
macdef NO_ALT_ENTER = $extval(uint, "DXGI_MWA_NO_ALT_ENTER")
val IID_DXGI: Guid = "mac#IID_IDXGIDevice"
val IID_FACTORY: Guid = "mac#IID_IDXGIFactory2"

typedef ChainDesc(w:int, h:int) = $extype_struct"DXGI_SWAP_CHAIN_DESC1" of {
    Width = uint(w), Height = uint(h), Format = uint, Stereo = int, SampleDesc = SampleDesc, BufferUsage = uint, BufferCount = uint,
    Scaling = uint, SwapEffect = uint, AlphaMode = uint, Flags = uint
}

fun dxgi_of{p:addr}{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkDxgi, 0)? @ p >> Com(d, DkDxgi, b) @ p |
    d: ptr(d), iid: &Guid, out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_QueryInterface"
fun adapter_of{p:addr}{d:addr}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkAdapter, 0)? @ p >> Com(d, DkAdapter, b) @ p |
    x: !Com(d, DkDxgi, 1), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#IDXGIDevice_GetAdapter"
fun factory_of{p:addr}{d:addr}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkFactory, 0)? @ p >> Com(d, DkFactory, b) @ p |
    x: !Com(d, DkAdapter, 1), iid: &Guid, out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#IDXGIAdapter_GetParent"
// Zincir aygitin nesnesidir; arka tamponundan henuz nesne alinmamistir.
fun CreateSwapChainForHwnd{p:addr}{d:agz}{l:agz}{n:int}{w,h:pos}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, m), pf: !ptr? @ p >> ptr(s) @ p |
    f: !Com(d, DkFactory, 1), d: ptr(d), hwnd: HwndAt(l), desc: &ChainDesc(w, h), full: ptr(null), restrict: ptr(null),
    out: ptr(p)
):<!exn,!ref,!wrt> #[s:addr;r,m:int | (r >= 0 && m == n + 1 && s > null) || (r < 0 && m == n)] (option_v(chain_v(s, d, 0, w, h), r >= 0) | int(r)) =
    "mac#IDXGIFactory2_CreateSwapChainForHwnd"
// Alt+Enter ile tam ekrana gecme kapatilir.
fun MakeWindowAssociation{d:addr}{l:agz}(
    cio: !WIN_IO(0) | f: !Com(d, DkFactory, 1), hwnd: HwndAt(l), flags: uint
):<!exn,!ref,!wrt> int = "mac#IDXGIFactory2_MakeWindowAssociation"
