// src/gfx_dx/d3d.sats
// Direct3D 11 sinir yuzu: gfx_dx'in TEK C yuzu. Takas zincirini PENCEREYE kuran cagrilar surf_dx_win32/dxgi.sats'tadir. COM
// yontemleri basligin satir ici C islevleridir (cmake/c_sysflags_dx.txt): elle C yoktur.
//
// Nesneler dogrusaldir ve sahipleri tiptedir (`assume` yok: degerleri yalniz asagidaki kurucular uretir):
//   dev_v(d, n)              d aygiti; n: ondan dogmus, henuz birakilmamis nesne. Aygit yalniz n = 0 iken birakilir.
//   ctx_v(c, d, m, t)        aygitin baglami; m = 1: halka eslenmis (cizilemez), t = 1: bagli bir cizim hedefi var
//   chain_v(s, d, k, w, h)   s takas zinciri (w x h); k: arka tamponunun disaridaki nesneleri. Boyutu degistirmek ve zinciri
//                            birakmak k = 0 ister
//   Com(d, k, b)             aygitin k turundeki nesnesi; b = 1: var, b = 0: kurucu basarisiz oldu (deger okunmaz)
//   BackAt(s, w, h, b)       s zincirinin arka tamponu (aygitin degil zincirin nesnesi); BackView(d, s, b) onun gorunumu
// Baska aygitin nesnesi, yanlis tur, sizinti ve cift birakma derlenmez (tests/negative/dx_*.dats).
//
// Her kurucunun HRESULT'u sonuca tipte baglidir: r >= 0 (SUCCEEDED) <-> nesne var (made). Kurucular ayni kaydi (Slot)
// doldurur, birakan da ayni kaydi alir: yarida kalan kurulum ile kapanis ayni yoldan gecer. HRESULT'un siniflari:
// gfx_dx/fate_pure.sats.
staload "sys/capability.sats"
staload "gfx_dx/vert_pure.sats"

// Dokunun boyu turdedir: kopya bolgesi iki dokunun da icinde kalmak zorundadir.
datasort dxkind =
    | DkVs of ()          // kose golgelendiricisi
    | DkPs of ()          // piksel golgelendiricisi
    | DkLayout of ()      // kose duzeni
    | DkRaster of ()      // tarama durumu
    | DkSampler of ()     // ornekleyici
    | DkBlend of (int)    // karisim durumu (gfx_dx/mix_pure.sats Mix)
    | DkRing of (int)     // kose halkasi; son yenilemeden beri yazilmis kose sayisi
    | DkTex of (int, int) // doku: genislik, yukseklik
    | DkSrv of ()         // dokunun okuma gorunumu
    | DkRtv of ()         // tile'in cizim hedefi gorunumu
    | DkDxgi of ()        // aygitin DXGI yuzu, bagdastiricisi ve ureteci (yalniz acilista: surf_dx_win32)
    | DkAdapter of ()
    | DkFactory of ()

// Cizim kaniti: gfx/gfx.sats GFX_IO ile ayni gorunum (o yuz bu arka ucun durum tipini, o da bu dosyayi ice alir).
stadef DX_IO = WIN_IO(1)

absview dev_v(d:addr, n:int)
absview ctx_v(c:addr, d:addr, m:int, t:int)
absview chain_v(s:addr, d:addr, k:int, w:int, h:int)
absvtype Com(d:addr, k:dxkind, b:int) = ptr
absvtype BackAt(s:addr, w:int, h:int, b:int) = ptr
absvtype BackView(d:addr, s:addr, b:int) = ptr
// Derlenmis golgelendirici (aygittan bagimsiz); l onun kimligidir.
absvtype BlobAt(l:addr, b:int) = ptr
abst@ype CodePtr(l:addr) = ptr
abst@ype CodeSize(l:addr) = size_t

// HRESULT ile nesne sayisi.
stadef made(r:int, b:int): bool = (r >= 0 && b == 1) || (r < 0 && b == 0)
// Kurucunun sonucu: ok ise nesne vardir.
vtypedef Slot(d:addr, k:dxkind, b:int) = @{ok = bool(b == 1), x = Com(d, k, b)}
vtypedef BackSlot(s:addr, w:int, h:int, b:int) = @{ok = bool(b == 1), x = BackAt(s, w, h, b)}
vtypedef ViewSlot(d:addr, s:addr, b:int) = @{ok = bool(b == 1), x = BackView(d, s, b)}

// Sabitler: degeri tipte olanlarin C'dekiyle esitligini baglama kapisi denetler (B007).
macdef HR_NOMEM_C = $extval(int(~2147024882), "E_OUTOFMEMORY")
macdef HR_REMOVED_C = $extval(int(~2005270523), "DXGI_ERROR_DEVICE_REMOVED")
macdef HR_HUNG_C = $extval(int(~2005270522), "DXGI_ERROR_DEVICE_HUNG")
macdef HR_RESET_C = $extval(int(~2005270521), "DXGI_ERROR_DEVICE_RESET")
macdef HR_DRIVER_C = $extval(int(~2005270496), "DXGI_ERROR_DRIVER_INTERNAL_ERROR")
macdef HR_OCCLUDED_C = $extval(int(142213121), "DXGI_STATUS_OCCLUDED")
macdef MAP_FRESH_C = $extval(int(4), "D3D11_MAP_WRITE_DISCARD")
macdef MAP_KEEP_C = $extval(int(5), "D3D11_MAP_WRITE_NO_OVERWRITE")
macdef DRIVER_HARDWARE = $extval(uint, "D3D_DRIVER_TYPE_HARDWARE")
macdef LEVEL_11_0 = $extval(uint, "D3D_FEATURE_LEVEL_11_0")
macdef LEVEL_10_1 = $extval(uint, "D3D_FEATURE_LEVEL_10_1")
macdef LEVEL_10_0 = $extval(uint, "D3D_FEATURE_LEVEL_10_0")
macdef SINGLE_THREADED = $extval(uint, "D3D11_CREATE_DEVICE_SINGLETHREADED")
macdef SDK_VERSION = $extval(uint, "D3D11_SDK_VERSION")
macdef COMPILE_STRICT = $extval(uint, "D3DCOMPILE_ENABLE_STRICTNESS")
macdef FMT_RGBA8 = $extval(uint, "DXGI_FORMAT_R8G8B8A8_UNORM")
macdef FMT_FLOAT2 = $extval(uint, "DXGI_FORMAT_R32G32_FLOAT")
macdef FMT_FLOAT4 = $extval(uint, "DXGI_FORMAT_R32G32B32A32_FLOAT")
macdef USAGE_DEFAULT = $extval(uint, "D3D11_USAGE_DEFAULT")
macdef USAGE_DYNAMIC = $extval(uint, "D3D11_USAGE_DYNAMIC")
macdef CPU_WRITE = $extval(uint, "D3D11_CPU_ACCESS_WRITE")
macdef BIND_VERTEX = $extval(uint, "D3D11_BIND_VERTEX_BUFFER")
macdef BIND_SRV = $extval(uint, "D3D11_BIND_SHADER_RESOURCE")
macdef BIND_SRV_RTV = $extval(uint, "(D3D11_BIND_SHADER_RESOURCE | D3D11_BIND_RENDER_TARGET)")
macdef PER_VERTEX = $extval(uint, "D3D11_INPUT_PER_VERTEX_DATA")
macdef TRIANGLE_LIST = $extval(uint, "D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST")
macdef FILL_SOLID = $extval(uint, "D3D11_FILL_SOLID")
macdef CULL_NONE = $extval(uint, "D3D11_CULL_NONE")
macdef FILTER_LINEAR = $extval(uint, "D3D11_FILTER_MIN_MAG_MIP_LINEAR")
macdef FILTER_POINT = $extval(uint, "D3D11_FILTER_MIN_MAG_MIP_POINT")
macdef ADDRESS_CLAMP = $extval(uint, "D3D11_TEXTURE_ADDRESS_CLAMP")
macdef COMPARE_NEVER = $extval(uint, "D3D11_COMPARISON_NEVER")
macdef BLEND_ZERO = $extval(uint, "D3D11_BLEND_ZERO")
macdef BLEND_ONE = $extval(uint, "D3D11_BLEND_ONE")
macdef BLEND_SRC_ALPHA = $extval(uint, "D3D11_BLEND_SRC_ALPHA")
macdef BLEND_INV_SRC_ALPHA = $extval(uint, "D3D11_BLEND_INV_SRC_ALPHA")
macdef BLEND_ADD = $extval(uint, "D3D11_BLEND_OP_ADD")
// Butun ornekler (OMSetBlendState).
#define SAMPLES_ALL 0xffffffffu
macdef WRITE_ALL = $extval(int(15), "D3D11_COLOR_WRITE_ENABLE_ALL")
macdef WRITE_RGB = $extval(int(7), "(D3D11_COLOR_WRITE_ENABLE_RED | D3D11_COLOR_WRITE_ENABLE_GREEN | D3D11_COLOR_WRITE_ENABLE_BLUE)")

// --- C yapilari ---
typedef SampleDesc = $extype_struct"DXGI_SAMPLE_DESC" of {Count = uint, Quality = uint}
typedef TexDesc(w:int, h:int) = $extype_struct"D3D11_TEXTURE2D_DESC" of {
    Width = uint(w), Height = uint(h), MipLevels = uint, ArraySize = uint, Format = uint, SampleDesc = SampleDesc, Usage = uint,
    BindFlags = uint, CPUAccessFlags = uint, MiscFlags = uint
}
typedef BufDesc = $extype_struct"D3D11_BUFFER_DESC" of {
    ByteWidth = uint, Usage = uint, BindFlags = uint, CPUAccessFlags = uint, MiscFlags = uint, StructureByteStride = uint
}
typedef ElemDesc = $extype_struct"D3D11_INPUT_ELEMENT_DESC" of {
    SemanticName = string, SemanticIndex = uint, Format = uint, InputSlot = uint, AlignedByteOffset = uint, InputSlotClass = uint,
    InstanceDataStepRate = uint
}
typedef RasterDesc = $extype_struct"D3D11_RASTERIZER_DESC" of {
    FillMode = uint, CullMode = uint, FrontCounterClockwise = int, DepthBias = int, DepthBiasClamp = float,
    SlopeScaledDepthBias = float, DepthClipEnable = int, ScissorEnable = int, MultisampleEnable = int, AntialiasedLineEnable = int
}
typedef SampDesc = $extype_struct"D3D11_SAMPLER_DESC" of {
    Filter = uint, AddressU = uint, AddressV = uint, AddressW = uint, MipLODBias = float, MaxAnisotropy = uint,
    ComparisonFunc = uint, BorderColor = @[float][4], MinLOD = float, MaxLOD = float
}
typedef TargetBlend = $extype_struct"D3D11_RENDER_TARGET_BLEND_DESC" of {
    BlendEnable = int, SrcBlend = uint, DestBlend = uint, BlendOp = uint, SrcBlendAlpha = uint, DestBlendAlpha = uint,
    BlendOpAlpha = uint, RenderTargetWriteMask = uchar
}
typedef BlendDesc = $extype_struct"D3D11_BLEND_DESC" of {
    AlphaToCoverageEnable = int, IndependentBlendEnable = int, RenderTarget = @[TargetBlend][8]
}
typedef Mapped(l:addr) = $extype_struct"D3D11_MAPPED_SUBRESOURCE" of {pData = ptr(l), RowPitch = uint, DepthPitch = uint}
typedef Port = $extype_struct"D3D11_VIEWPORT" of {
    TopLeftX = float, TopLeftY = float, Width = float, Height = float, MinDepth = float, MaxDepth = float
}
// Kopya bolgesi [x0, x1) x [y0, y1); satir 0 dokunun ilk satiri.
typedef Box(x0:int, y0:int, x1:int, y1:int) = $extype_struct"D3D11_BOX" of {
    left = uint(x0), top = uint(y0), front = uint(0), right = uint(x1), bottom = uint(y1), back = uint(1)
}
typedef Guid = $extype_struct"GUID" of {Data1 = uint}
val IID_BACK: Guid = "mac#IID_ID3D11Texture2D"

// --- Aygit ---
fun D3D11CreateDevice{p2:addr}{p1:addr}(
    cio: !WIN_IO(0), pf1: !ptr? @ p1 >> ptr(d) @ p1, pf2: !ptr? @ p2 >> ptr(c) @ p2 |
    adapter: ptr(null), driver: uint, software: ptr(null), flags: uint, levels: &(@[uint][3]), n: uint(3),
    sdk: uint, dev: ptr(p1), level: ptr(null), ctx: ptr(p2)
):<!exn,!ref,!wrt> #[d,c:addr;r:int | r < 0 || (d > null && c > null)] (
    option_v(@(dev_v(d, 1), ctx_v(c, d, 0, 0)), r >= 0) | int(r)
) = "mac#D3D11CreateDevice"

// --- Birakma ---
// Donus kalan basvuru sayisidir. Yalniz nesnenin sayaci azalir: etki kaniti istemez (kapanista yuzey artik yoktur). Hepsinin
// ilk uc yontemi IUnknown'undur; birakma o yuzden calisir.
fun dev_release{d:agz}(pd: dev_v(d, 0) | d: ptr(d)):<!wrt> uint = "mac#IUnknown_Release"
fun ctx_release{d:addr}{c:agz}{n,t:int}(
    pd: !dev_v(d, n) >> dev_v(d, n - 1), pc: ctx_v(c, d, 0, t) | c: ptr(c)
):<!wrt> uint = "mac#IUnknown_Release"
fun chain_release{d:addr}{s:agz}{n,w,h:int}(
    pd: !dev_v(d, n) >> dev_v(d, n - 1), ps: chain_v(s, d, 0, w, h) | s: ptr(s)
):<!wrt> uint = "mac#IUnknown_Release"
fun com_release{d:addr}{k:dxkind}{n:int}(
    pd: !dev_v(d, n) >> dev_v(d, n - 1) | x: Com(d, k, 1)
):<!wrt> uint = "mac#IUnknown_Release"
fun back_release{d,s:addr}{k,w,h:int}(
    ps: !chain_v(s, d, k, w, h) >> chain_v(s, d, k - 1, w, h) | x: BackAt(s, w, h, 1)
):<!wrt> uint = "mac#IUnknown_Release"
// Gorunum hem aygitin hem zincirin nesnesidir.
fun view_release{d,s:addr}{n,k,w,h:int}(
    pd: !dev_v(d, n) >> dev_v(d, n - 1), ps: !chain_v(s, d, k, w, h) >> chain_v(s, d, k - 1, w, h) | x: BackView(d, s, 1)
):<!wrt> uint = "mac#IUnknown_Release"
// Kurulamamis nesne: COM cagrisi yoktur, yalniz deger tuketilir. none: hic denenmemis kurucunun sonucu.
fun com_none{d:addr}{k:dxkind}():<> Com(d, k, 0) = "mac#atspre_ptr_null"
fun com_absent{d:addr}{k:dxkind}(x: Com(d, k, 0)):<> bool = "mac#atspre_ptr_is_null"
fun back_absent{s:addr}{w,h:int}(x: BackAt(s, w, h, 0)):<> bool = "mac#atspre_ptr_is_null"
fun view_none{d,s:addr}():<> BackView(d, s, 0) = "mac#atspre_ptr_null"
fun view_absent{d,s:addr}(x: BackView(d, s, 0)):<> bool = "mac#atspre_ptr_is_null"

// --- Golgelendirici ---
// Hata metni istenmez: kaynak sabittir (gfx_dx/hlsl_pure.sats), derlenmemesi kurulum hatasidir.
fun D3DCompile{p:addr}{n:int}(
    cio: !WIN_IO(0), pf: !BlobAt(null, 0)? @ p >> BlobAt(l, b) @ p |
    src: string(n), n: size_t(n), name: ptr(null), defs: ptr(null), incl: ptr(null), entry: string,
    target: string, flags: uint, effects: uint, code: ptr(p), errors: ptr(null)
):<!exn,!ref,!wrt> #[l:addr;r,b:int | made(r, b)] int(r) = "mac#D3DCompile"
fun blob_code{l:addr}(x: !BlobAt(l, 1)):<> CodePtr(l) = "mac#ID3D10Blob_GetBufferPointer"
fun blob_size{l:addr}(x: !BlobAt(l, 1)):<> CodeSize(l) = "mac#ID3D10Blob_GetBufferSize"
fun blob_release{l:addr}(x: BlobAt(l, 1)):<!wrt> uint = "mac#IUnknown_Release"
fun blob_absent{l:addr}(x: BlobAt(l, 0)):<> bool = "mac#atspre_ptr_is_null"
fun CreateVertexShader{p:addr}{d:agz}{l:addr}{n,e:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkVs, 0)? @ p >> Com(d, DkVs, b) @ p |
    d: ptr(d), code: CodePtr(l), size: CodeSize(l), linkage: ptr(null), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateVertexShader"
fun CreatePixelShader{p:addr}{d:agz}{l:addr}{n,e:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkPs, 0)? @ p >> Com(d, DkPs, b) @ p |
    d: ptr(d), code: CodePtr(l), size: CodeSize(l), linkage: ptr(null), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreatePixelShader"
fun CreateInputLayout{p:addr}{d:agz}{l:addr}{n,e:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkLayout, 0)? @ p >> Com(d, DkLayout, b) @ p |
    d: ptr(d), elems: &(@[ElemDesc][3]), count: uint(3), code: CodePtr(l), size: CodeSize(l), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateInputLayout"

// --- Durum nesneleri ---
fun CreateRasterizerState{p:addr}{d:agz}{n,e:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkRaster, 0)? @ p >> Com(d, DkRaster, b) @ p |
    d: ptr(d), desc: &RasterDesc, out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateRasterizerState"
fun CreateSamplerState{p:addr}{d:agz}{n,e:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkSampler, 0)? @ p >> Com(d, DkSampler, b) @ p |
    d: ptr(d), desc: &SampDesc, out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateSamplerState"
// i: tanimi veren denklem (gfx_dx/mix_pure.sats). Karisim nesnesinin tek kurucusu gpu.dats mix_make'tir (check_rules G35).
fun CreateBlendState{p:addr}{d:agz}{n,e,i:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkBlend(i), 0)? @ p >> Com(d, DkBlend(i), b) @ p |
    d: ptr(d), desc: &BlendDesc, out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateBlendState"

// --- Dokular ve kose halkasi ---
// e: 0 acilista (CONN_IO), 1 kosarken (DX_IO; cagiran MEM_IO'yu da odunc alir). Bellek yetmezse r = E_OUTOFMEMORY.
fun CreateTexture2D{p:addr}{d:agz}{n,e:int}{w,h:pos}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkTex(w, h), 0)? @ p >> Com(d, DkTex(w, h), b) @ p |
    d: ptr(d), desc: &TexDesc(w, h), init: ptr(null), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateTexture2D"
fun CreateShaderResourceView{p:addr}{d:agz}{n,e,w,h:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkSrv, 0)? @ p >> Com(d, DkSrv, b) @ p |
    d: ptr(d), tex: !Com(d, DkTex(w, h), 1), desc: ptr(null), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateShaderResourceView"
fun CreateRenderTargetView{p:addr}{d:agz}{n,e,w,h:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkRtv, 0)? @ p >> Com(d, DkRtv, b) @ p |
    d: ptr(d), tex: !Com(d, DkTex(w, h), 1), desc: ptr(null), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateRenderTargetView"
// Yeni tampon DOLU sayilir: ilk esleme onu yeniler (MAP_FRESH), icerigi belirsiz yer ekran kartina gosterilmez.
fun CreateBuffer{p:addr}{d:agz}{n,e:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), pf: !Com(d, DkRing(RING_N), 0)? @ p >> Com(d, DkRing(RING_N), b) @ p |
    d: ptr(d), desc: &BufDesc, init: ptr(null), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateBuffer"

// --- Kose halkasina yazma ---
// Esleme yalniz [v, RING_N) yerlerini verir (q: ilk serbest yer); [0, v) ekran kartinin okuyor olabilecegi koselerdir ve
// yazma izni TIPTE verilmez. Yeni bellekte (MAP_FRESH) v = 0'dir. Bellek yalniz yazilir: gorunum `Vert?`tir, okunamaz.
absview kept_v(l:addr, v:int, q:addr)
fun ring_map{d:addr}{c:agz}{mode,u,v,t:int | map_from(mode, u, v)}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) >> ctx_v(c, d, b, t) |
    c: ptr(c), x: !Com(d, DkRing(u), 1) >> Com(d, DkRing(z), 1), sub: uint(0), mode: int(mode), flags: uint(0),
    out: &Mapped(null)? >> Mapped(l)
):<!exn,!ref,!wrt> #[l,q:addr;r,b,z:int | made(r, b); (b == 1 && z == v) || (b == 0 && z == u); q == l + v * sizeof(Vert)] (
    option_v(@(kept_v(l, v, q), array_v(Vert?, q, RING_N - v)), r >= 0) | int(r)
) = "mac#ID3D11DeviceContext_Map"
// Yazilan n kose cizilebilir (inked_v). Gorunumler geri verilmeden esleme bitmez, bitmeden cizilmez.
absview inked_v(d:addr, v:int, n:int)
fun ring_unmap{d:addr}{c:agz}{l,q:addr}{v,n,t:nat | v + n <= RING_N}(
    gio: !DX_IO, pc: !ctx_v(c, d, 1, t) >> ctx_v(c, d, 0, t), pk: kept_v(l, v, q), pw: array_v(Vert, q, n),
    pr: array_v(Vert?, q + n * sizeof(Vert), RING_N - v - n) |
    c: ptr(c), x: !Com(d, DkRing(v), 1) >> Com(d, DkRing(v + n), 1), sub: uint(0)
):<!exn,!ref,!wrt> (inked_v(d, v, n) | void) = "mac#ID3D11DeviceContext_Unmap"

// --- Cizim ---
fun ctx_draw{d:addr}{c:agz}{v,n:nat}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, 1), pi: inked_v(d, v, n) | c: ptr(c), n: uint(n), v: uint(v)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_Draw"
fun ctx_target{p:addr}{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) >> ctx_v(c, d, 0, 1), pf: !Com(d, DkRtv, 1) @ p |
    c: ptr(c), n: uint(1), view: ptr(p), depth: ptr(null)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_OMSetRenderTargets"
fun ctx_target_back{p:addr}{d:addr}{c:agz}{s:addr}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) >> ctx_v(c, d, 0, 1), pf: !BackView(d, s, 1) @ p |
    c: ptr(c), n: uint(1), view: ptr(p), depth: ptr(null)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_OMSetRenderTargets"
fun ctx_target_none{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) >> ctx_v(c, d, 0, 0) | c: ptr(c), n: uint(0), view: ptr(null), depth: ptr(null)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_OMSetRenderTargets"
fun ctx_blend{d:addr}{c:agz}{i,t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkBlend(i), 1), factor: ptr(null), mask: uint
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_OMSetBlendState"
fun ctx_port{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), n: uint(1), p: &Port
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_RSSetViewports"
fun ctx_ps{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkPs, 1), inst: ptr(null), n: uint(0)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_PSSetShader"
fun ctx_srv{p:addr}{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t), pf: !Com(d, DkSrv, 1) @ p | c: ptr(c), slot: uint(0), n: uint(1), view: ptr(p)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_PSSetShaderResources"
fun ctx_sampler{p:addr}{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t), pf: !Com(d, DkSampler, 1) @ p | c: ptr(c), slot: uint(0), n: uint(1), smp: ptr(p)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_PSSetSamplers"
fun ctx_clear{d:addr}{c:agz}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkRtv, 1), rgba: &(@[float][4])
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_ClearRenderTargetView"
fun ctx_clear_back{d:addr}{c:agz}{s:addr}{t:int}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !BackView(d, s, 1), rgba: &(@[float][4])
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_ClearRenderTargetView"

// Acilista bir kez baglanan, sonra hic degismeyen durum.
fun ctx_layout{d:addr}{c:agz}{t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkLayout, 1)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_IASetInputLayout"
fun ctx_topology{d:addr}{c:agz}{t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t) | c: ptr(c), topology: uint
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_IASetPrimitiveTopology"
fun ctx_vs{d:addr}{c:agz}{t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkVs, 1), inst: ptr(null), n: uint(0)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_VSSetShader"
fun ctx_raster{d:addr}{c:agz}{t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkRaster, 1)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_RSSetState"
fun ctx_ring{p:addr}{d:addr}{c:agz}{u,t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t), pf: !Com(d, DkRing(u), 1) @ p |
    c: ptr(c), slot: uint(0), n: uint(1), ring: ptr(p), stride: &uint, offset: &uint
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_IASetVertexBuffers"

// --- Kopya ---
// Kaynak bolgesi [x0, x1) x [y0, y1) kaynagin, hedefteki yeri (dx, dy) hedefin icindedir (tipte).
stadef copy_in(sw:int, sh:int, dw:int, dh:int, x0:int, y0:int, x1:int, y1:int, dx:int, dy:int): bool =
    0 <= x0 && x0 < x1 && x1 <= sw && 0 <= y0 && y0 < y1 && y1 <= sh && 0 <= dx && dx + x1 - x0 <= dw && 0 <= dy && dy + y1 - y0 <= dh
fun ctx_copy{d:addr}{c:agz}{t,sw,sh,dw,dh,x0,y0,x1,y1,dx,dy:int | copy_in(sw, sh, dw, dh, x0, y0, x1, y1, dx, dy)}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) |
    c: ptr(c), dst: !Com(d, DkTex(dw, dh), 1), dsub: uint(0), dx: uint(dx), dy: uint(dy), dz: uint(0),
    src: !Com(d, DkTex(sw, sh), 1), ssub: uint(0), box: &Box(x0, y0, x1, y1)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_CopySubresourceRegion"
fun ctx_copy_back{d:addr}{c:agz}{s:addr}{t,sw,sh,dw,dh,x0,y0,x1,y1,dx,dy:int | copy_in(sw, sh, dw, dh, x0, y0, x1, y1, dx, dy)}(
    gio: !DX_IO, pc: !ctx_v(c, d, 0, t) |
    c: ptr(c), dst: !Com(d, DkTex(dw, dh), 1), dsub: uint(0), dx: uint(dx), dy: uint(dy), dz: uint(0),
    src: !BackAt(s, sw, sh, 1), ssub: uint(0), box: &Box(x0, y0, x1, y1)
):<!exn,!ref,!wrt> void = "mac#ID3D11DeviceContext_CopySubresourceRegion"

// --- Takas zinciri ---
fun chain_buffer{p:addr}{d:addr}{s:agz}{e,k,w,h:int}(
    io: !WIN_IO(e), ps: !chain_v(s, d, k, w, h) >> chain_v(s, d, k + b, w, h), pf: !BackAt(s, w, h, 0)? @ p >> BackAt(s, w, h, b) @ p |
    s: ptr(s), index: uint(0), iid: &Guid, out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#IDXGISwapChain1_GetBuffer"
fun chain_view{p:addr}{d:agz}{s:agz}{n,e,k,w,h:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), ps: !chain_v(s, d, k, w, h) >> chain_v(s, d, k + b, w, h),
    pf: !BackView(d, s, 0)? @ p >> BackView(d, s, b) @ p |
    d: ptr(d), tex: !BackAt(s, w, h, 1), desc: ptr(null), out: ptr(p)
):<!exn,!ref,!wrt> #[r,b:int | made(r, b)] int(r) = "mac#ID3D11Device_CreateRenderTargetView"
// Arka tamponun hicbir nesnesi kalmamis (k = 0) ve baglamda bagli hedef olmamalidir (t = 0). Basarisizsa boyut degismez.
fun chain_resize{c,d:addr}{s:agz}{ow,oh:int}{w,h:pos}(
    gio: !DX_IO, ps: !chain_v(s, d, 0, ow, oh) >> chain_v(s, d, 0, nw, nh), pc: !ctx_v(c, d, 0, 0) |
    s: ptr(s), count: uint(0), w: uint(w), h: uint(h), format: uint, flags: uint
):<!exn,!ref,!wrt> #[r,nw,nh:int | (r >= 0 && nw == w && nh == h) || (r < 0 && nw == ow && nh == oh)] int(r) =
    "mac#IDXGISwapChain1_ResizeBuffers"
// Cevirmeli zincirde sunma, arka tamponu baglamdan cozer (t = 0): sonraki cizim hedefini yeniden baglar.
fun chain_present{c,d:addr}{s:agz}{t,k,w,h:int}(
    gio: !DX_IO, ps: !chain_v(s, d, k, w, h), pc: !ctx_v(c, d, 0, t) >> ctx_v(c, d, 0, 0) |
    s: ptr(s), interval: uint, flags: uint
):<!exn,!ref,!wrt> int = "mac#IDXGISwapChain1_Present"
