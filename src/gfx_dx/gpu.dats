// src/gfx_dx/gpu.dats
// Aygitin nesnelerini kurma ve birakma (gpu.sats). Burada karar yoktur: sayilar d3d.sats sabitlerinden ve saf dosyalardandir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/bounded_uint.hats"
#include "sys/narrow.hats"
staload "sys/units.sats"
staload "sys/capability.sats"
staload "sys/mem_io.sats"
staload "canvas/layer_box.sats"
staload "gfx_dx/d3d.sats"
staload "gfx_dx/mix_pure.sats"
staload "gfx_dx/hlsl_pure.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/fate_pure.sats"
staload "gfx_dx/tiles.sats"
staload "gfx_dx/gpu.sats"
staload "gfx_state.sats"

implement place(p) = p

implement released(n) = ()

fn gone(null: bool):<> void = ()

implement slot_free(pd | x) = let
    val @{ok = ok, x = c} = x
in
    if ok then released(com_release(pd | c)) else gone(com_absent(c))
end

// --- Golgelendiriciler ---
vtypedef BlobSlot(l:addr, b:int) = @{ok = bool(b == 1), x = BlobAt(l, b)}

fn blob_make(cio: !WIN_IO(0) | src: Hlsl, target: string):<!exn,!ref,!wrt> [l:addr;b:nat | b <= 1] BlobSlot(l, b) = let
    var x: BlobAt(null, 0)?
    val at_x = place(addr@x)
    val r = D3DCompile(
        cio, view@x | src, string1_length(src), the_null_ptr, the_null_ptr, the_null_ptr, "main", target, COMPILE_STRICT, 0u, at_x, the_null_ptr
    )
in
    @{ok = hr_ok(r), x = x}
end

fn blob_free{l:addr}{b:nat | b <= 1}(x: BlobSlot(l, b)):<!wrt> void =
    let val @{ok = ok, x = b} = x in if ok then released(blob_release(b)) else gone(blob_absent(b)) end

fn vs_make{d:agz}{n:int}{l:addr}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), code: !BlobAt(l, 1)
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkVs, b) = let
    var x: Com(d, DkVs, 0)?
    val at_x = place(addr@x)
    val r = CreateVertexShader(cio, pd, view@x | d, blob_code(code), blob_size(code), the_null_ptr, at_x)
in
    @{ok = hr_ok(r), x = x}
end

// Kosenin alanlari (vert_pure.sats Vert): konum, doku koordinati, renk.
fn layout_make{d:agz}{n:int}{l:addr}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), code: !BlobAt(l, 1)
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkLayout, b) = let
    fn elem(name: string, format: uint, at: uint):<!wrt> ElemDesc = let
        var e: ElemDesc
        val () = e.SemanticName := name
        val () = e.SemanticIndex := 0u
        val () = e.Format := format
        val () = e.InputSlot := 0u
        val () = e.AlignedByteOffset := at
        val () = e.InputSlotClass := PER_VERTEX
        val () = e.InstanceDataStepRate := 0u
    in
        e
    end
    var es = @[ElemDesc][3](
        elem("POSITION", FMT_FLOAT2, 0u), elem("TEXCOORD", FMT_FLOAT2, VERT_UV_AT), elem("COLOR", FMT_FLOAT4, VERT_COLOR_AT)
    )
    var x: Com(d, DkLayout, 0)?
    val at_x = place(addr@x)
    val r = CreateInputLayout(cio, pd, view@x | d, es, 3u, blob_code(code), blob_size(code), at_x)
in
    @{ok = hr_ok(r), x = x}
end

fn ps_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), src: Hlsl
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkPs, b) = let
    val @{ok = ok, x = code} = blob_make(cio | src, "ps_4_0")
in
    if ok then let
        var x: Com(d, DkPs, 0)?
        val at_x = place(addr@x)
        val r = CreatePixelShader(cio, pd, view@x | d, blob_code(code), blob_size(code), the_null_ptr, at_x)
        val () = released(blob_release(code))
    in
        @{ok = hr_ok(r), x = x}
    end else let
        val () = gone(blob_absent(code))
    in
        @{ok = false, x = com_none()}
    end
end

fn shaders_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + a + b + c + e) | d: ptr(d)
):<!exn,!ref,!wrt> #[a,b,c,e:nat | a <= 1; b <= 1; c <= 1; e <= 1] ShadersAt(d, a, b, c, e) = let
    val flat = ps_make(cio, pd | d, hlsl_flat())
    val textured = ps_make(cio, pd | d, hlsl_textured())
    val @{ok = ok, x = code} = blob_make(cio | hlsl_vertex(), "vs_4_0")
in
    if ok then let
        val vertex = vs_make(cio, pd | d, code)
        val layout = layout_make(cio, pd | d, code)
        val () = released(blob_release(code))
    in
        @{vertex = vertex, flat = flat, textured = textured, layout = layout}
    end else let
        val () = gone(blob_absent(code))
    in
        @{vertex = @{ok = false, x = com_none()}, flat = flat, textured = textured, layout = @{ok = false, x = com_none()}}
    end
end

fn shaders_free{d:addr}{n:int}{a,b,c,e:nat | a <= 1; b <= 1; c <= 1; e <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - a - b - c - e) | y: ShadersAt(d, a, b, c, e)
):<!wrt> void = let
    val @{vertex = vertex, flat = flat, textured = textured, layout = layout} = y
    val () = slot_free(pd | vertex)
    val () = slot_free(pd | flat)
    val () = slot_free(pd | textured)
in
    slot_free(pd | layout)
end

// --- Durum nesneleri ---
// Yuz ayiklanmaz (dortgenlerin yonu serbesttir), kirpma dikdortgeni ve kenar yumusatma yoktur.
fn raster_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d)
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkRaster, b) = let
    var q: RasterDesc
    val () = q.FillMode := FILL_SOLID
    val () = q.CullMode := CULL_NONE
    val () = q.FrontCounterClockwise := 0
    val () = q.DepthBias := 0
    val () = q.DepthBiasClamp := 0.0f
    val () = q.SlopeScaledDepthBias := 0.0f
    val () = q.DepthClipEnable := 1
    val () = q.ScissorEnable := 0
    val () = q.MultisampleEnable := 0
    val () = q.AntialiasedLineEnable := 0
    var x: Com(d, DkRaster, 0)?
    val at_x = place(addr@x)
    val r = CreateRasterizerState(cio, pd, view@x | d, q, at_x)
in
    @{ok = hr_ok(r), x = x}
end

// Dokular tek duzeydedir (MipLevels = 1): MinLOD = MaxLOD = 0.
fn sampler_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), filter: uint
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkSampler, b) = let
    var q: SampDesc
    val () = q.Filter := filter
    val () = q.AddressU := ADDRESS_CLAMP
    val () = q.AddressV := ADDRESS_CLAMP
    val () = q.AddressW := ADDRESS_CLAMP
    val () = q.MipLODBias := 0.0f
    val () = q.MaxAnisotropy := 1u
    val () = q.ComparisonFunc := COMPARE_NEVER
    val () = array_initize_elt<float>(q.BorderColor, i2sz(4), 0.0f)
    val () = q.MinLOD := 0.0f
    val () = q.MaxLOD := 0.0f
    var x: Com(d, DkSampler, 0)?
    val at_x = place(addr@x)
    val r = CreateSamplerState(cio, pd, view@x | d, q, at_x)
in
    @{ok = hr_ok(r), x = x}
end

fn states_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + a + b + c) | d: ptr(d)
):<!exn,!ref,!wrt> #[a,b,c:nat | a <= 1; b <= 1; c <= 1] StatesAt(d, a, b, c) = let
    val raster = raster_make(cio, pd | d)
    val smooth = sampler_make(cio, pd | d, FILTER_LINEAR)
    val sharp = sampler_make(cio, pd | d, FILTER_POINT)
in
    @{raster = raster, smooth = smooth, sharp = sharp}
end

fn states_free{d:addr}{n:int}{a,b,c:nat | a <= 1; b <= 1; c <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - a - b - c) | y: StatesAt(d, a, b, c)
):<!wrt> void = let
    val @{raster = raster, smooth = smooth, sharp = sharp} = y
    val () = slot_free(pd | raster)
    val () = slot_free(pd | smooth)
in
    slot_free(pd | sharp)
end

// --- Karisim ---
// Denklemin carpanlari (mix_pure.sats mix_row): bu dosya disinda karisim nesnesi kurulmaz, nesne yalniz kendi denklemiyle
// secilir (dx_store.dats use_mix). Tile ve dab karisiminin tek yolu budur (check_rules G35).
fn factor_code(f: Factor):<> uint =
    case+ f of
    | FactorZero() => BLEND_ZERO
    | FactorOne() => BLEND_ONE
    | FactorSrcAlpha() => BLEND_SRC_ALPHA
    | FactorInvSrcAlpha() => BLEND_INV_SRC_ALPHA

fn write_mask(alpha: bool):<> uchar = if alpha then uchar_of_byte(WRITE_ALL) else uchar_of_byte(WRITE_RGB)

fn mix_make{d:agz}{n:int}{i,s,t:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), m: Mix(i, s, t)
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkBlend(i), b) = let
    val row = mix_row(m)
    var one: TargetBlend
    val () = one.BlendEnable := 1
    val () = one.SrcBlend := factor_code(row.src)
    val () = one.DestBlend := factor_code(row.dst)
    val () = one.BlendOp := BLEND_ADD
    val () = one.SrcBlendAlpha := factor_code(row.src)
    val () = one.DestBlendAlpha := factor_code(row.dst)
    val () = one.BlendOpAlpha := BLEND_ADD
    val () = one.RenderTargetWriteMask := write_mask(row.alpha)
    var q: BlendDesc
    val () = q.AlphaToCoverageEnable := 0
    val () = q.IndependentBlendEnable := 0
    val () = array_initize_elt<TargetBlend>(q.RenderTarget, i2sz(8), one)
    var x: Com(d, DkBlend(i), 0)?
    val at_x = place(addr@x)
    val r = CreateBlendState(cio, pd, view@x | d, q, at_x)
in
    @{ok = hr_ok(r), x = x}
end

fn mixes_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + a + b + c + e) | d: ptr(d)
):<!exn,!ref,!wrt> #[a,b,c,e:nat | a <= 1; b <= 1; c <= 1; e <= 1] MixesAt(d, a, b, c, e) = let
    val over = mix_make(cio, pd | d, MixOver())
    val erase = mix_make(cio, pd | d, MixErase())
    val onto = mix_make(cio, pd | d, MixOnto())
    val straight = mix_make(cio, pd | d, MixStraight())
in
    @{over = over, erase = erase, onto = onto, straight = straight}
end

fn mixes_free{d:addr}{n:int}{a,b,c,e:nat | a <= 1; b <= 1; c <= 1; e <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - a - b - c - e) | y: MixesAt(d, a, b, c, e)
):<!wrt> void = let
    val @{over = over, erase = erase, onto = onto, straight = straight} = y
    val () = slot_free(pd | over)
    val () = slot_free(pd | erase)
    val () = slot_free(pd | onto)
in
    slot_free(pd | straight)
end

// --- Kose halkasi ---
fn ring_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d)
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkRing(RING_N), b) = let
    var q: BufDesc
    val () = q.ByteWidth := RING_BYTES
    val () = q.Usage := USAGE_DYNAMIC
    val () = q.BindFlags := BIND_VERTEX
    val () = q.CPUAccessFlags := CPU_WRITE
    val () = q.MiscFlags := 0u
    val () = q.StructureByteStride := 0u
    var x: Com(d, DkRing(RING_N), 0)?
    val at_x = place(addr@x)
    val r = CreateBuffer(cio, pd, view@x | d, q, the_null_ptr, at_x)
in
    @{ok = hr_ok(r), x = x}
end

// --- Dokular ---
// Tek duzey, RGBA8, ekran karti bellegi. last: son HRESULT.
fn tex_make{d:agz}{n,e:int}{w,h:pos | w <= SIDE_MAX; h <= SIDE_MAX}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), w: int(w), h: int(h), bind: uint, last: &int >> _
):<!exn,!ref,!wrt> #[b:nat | b <= 1] Slot(d, DkTex(w, h), b) = let
    var q: TexDesc(w, h)
    val () = q.Width := g1int2uint_int_uint(w)
    val () = q.Height := g1int2uint_int_uint(h)
    val () = q.MipLevels := 1u
    val () = q.ArraySize := 1u
    val () = q.Format := FMT_RGBA8
    val () = q.SampleDesc.Count := 1u
    val () = q.SampleDesc.Quality := 0u
    val () = q.Usage := USAGE_DEFAULT
    val () = q.BindFlags := bind
    val () = q.CPUAccessFlags := 0u
    val () = q.MiscFlags := 0u
    var x: Com(d, DkTex(w, h), 0)?
    val at_x = place(addr@x)
    val r = CreateTexture2D(io, pd, view@x | d, q, the_null_ptr, at_x)
    val () = last := r
in
    @{ok = hr_ok(r), x = x}
end

// Dokunun okuma gorunumu; doku yoksa denenmez.
fn srv_make{d:agz}{n,e:int}{w,h:int}{a:nat | a <= 1}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), tex: &Slot(d, DkTex(w, h), a), last: &int >> _
):<!exn,!ref,!wrt> #[b:nat | b <= a] Slot(d, DkSrv, b) =
    if tex.ok then let
        var x: Com(d, DkSrv, 0)?
        val at_x = place(addr@x)
        val r = CreateShaderResourceView(io, pd, view@x | d, tex.x, the_null_ptr, at_x)
        val () = last := r
    in
        @{ok = hr_ok(r), x = x}
    end else
        @{ok = false, x = com_none()}

fn rtv_make{d:agz}{n,e:int}{w,h:int}{a:nat | a <= 1}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b) | d: ptr(d), tex: &Slot(d, DkTex(w, h), a), last: &int >> _
):<!exn,!ref,!wrt> #[b:nat | b <= a] Slot(d, DkRtv, b) =
    if tex.ok then let
        var x: Com(d, DkRtv, 0)?
        val at_x = place(addr@x)
        val r = CreateRenderTargetView(io, pd, view@x | d, tex.x, the_null_ptr, at_x)
        val () = last := r
    in
        @{ok = hr_ok(r), x = x}
    end else
        @{ok = false, x = com_none()}

fn pool_make{d:agz}{n:int}(
    cio: !WIN_IO(0), pd: !dev_v(d, n) >> dev_v(d, n + a + b + c + e + f) | d: ptr(d)
):<!exn,!ref,!wrt> #[a,b,c,e,f:nat | a <= 1; b <= 1; c <= 1; e <= 1; f <= 1] PoolAt(d, a, b, c, e, f) = let
    var r: int = 0
    val at0 = tex_make(cio, pd | d, ATLAS_SIDE, ATLAS_SIDE, BIND_SRV, r)
    val at1 = tex_make(cio, pd | d, ATLAS_SIDE, ATLAS_SIDE, BIND_SRV, r)
    val at2 = tex_make(cio, pd | d, ATLAS_SIDE, ATLAS_SIDE, BIND_SRV, r)
    val at3 = tex_make(cio, pd | d, ATLAS_SIDE, ATLAS_SIDE, BIND_SRV, r)
    val scratch = tex_make(cio, pd | d, PATCH_SIDE, PATCH_SIDE, BIND_SRV, r)
in
    @{at0 = at0, at1 = at1, at2 = at2, at3 = at3, scratch = scratch}
end

fn pool_free{d:addr}{n:int}{a,b,c,e,f:nat | a <= 1; b <= 1; c <= 1; e <= 1; f <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - a - b - c - e - f) | y: PoolAt(d, a, b, c, e, f)
):<!wrt> void = let
    val @{at0 = at0, at1 = at1, at2 = at2, at3 = at3, scratch = scratch} = y
    val () = slot_free(pd | at0)
    val () = slot_free(pd | at1)
    val () = slot_free(pd | at2)
    val () = slot_free(pd | at3)
in
    slot_free(pd | scratch)
end

// --- Pencere boyundaki nesneler ---
implement back_make{d,s}{n,e}{w,h}(io, pd, ps | d, s, last) = let
    var iid: Guid = IID_BACK
    var x: BackAt(s, w, h, 0)?
    val at_x = place(addr@x)
    val r = chain_buffer(io, ps, view@x | s, 0u, iid, at_x)
    val () = last := r
in
    if hr_ok(r) then let
        var v: BackView(d, s, 0)?
        val at_v = place(addr@v)
        val r = chain_view(io, pd, ps, view@v | d, x, the_null_ptr, at_v)
        val () = last := r
    in
        @{back = @{ok = true, x = x}, view = @{ok = hr_ok(r), x = v}}
    end else
        @{back = @{ok = false, x = x}, view = @{ok = false, x = view_none()}}
end

fn view_free{d,s:addr}{n,k,w,h:int}{b:nat | b <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - b), ps: !chain_v(s, d, k, w, h) >> chain_v(s, d, k - b, w, h) | v: ViewSlot(d, s, b)
):<!wrt> void = let
    val @{ok = ok, x = x} = v
in
    if ok then released(view_release(pd, ps | x)) else gone(view_absent(x))
end

fn buffer_free{d,s:addr}{k,w,h:int}{b:nat | b <= 1}(
    ps: !chain_v(s, d, k, w, h) >> chain_v(s, d, k - b, w, h) | v: BackSlot(s, w, h, b)
):<!wrt> void = let
    val @{ok = ok, x = x} = v
in
    if ok then released(back_release(ps | x)) else gone(back_absent(x))
end

implement back_free(pd, ps | y) = let
    val @{back = back, view = view} = y
    val () = view_free(pd, ps | view)
in
    buffer_free(ps | back)
end

implement dock_make(io, pd | d, w, h, last) = let
    var tex = tex_make(io, pd | d, w, h, BIND_SRV, last)
    val srv = srv_make(io, pd | d, tex, last)
in
    @{tex = tex, srv = srv}
end

implement dock_free(pd | y) = let
    val @{tex = tex, srv = srv} = y
    val () = slot_free(pd | srv)
in
    slot_free(pd | tex)
end

// --- Tile ---
implement tile_make{d}{n}(mio, gio, pd | d, y, last) = let
    var tex = tex_make(gio, pd | d, TILE_SIDE, TILE_SIDE, BIND_SRV_RTV, last)
    val srv = srv_make(gio, pd | d, tex, last)
    val rtv = rtv_make(gio, pd | d, tex, last)
    val @{ok = a, x = t} = tex
    val @{ok = b, x = s} = srv
    val @{ok = c, x = v} = rtv
in
    if a then
        if b then
            if c then let
                val () = y := @{tex = t, srv = s, rtv = v}
                prval () = opt_some{TileGpu(d)}(y)
            in
                true
            end else let
                val () = gone(com_absent(v))
                val () = released(com_release(pd | s))
                val () = released(com_release(pd | t))
                prval () = opt_none{TileGpu(d)}(y)
            in
                false
            end
        else let
            val () = gone(com_absent(s))
            val () = slot_free(pd | @{ok = c, x = v})
            val () = released(com_release(pd | t))
            prval () = opt_none{TileGpu(d)}(y)
        in
            false
        end
    else let
        val () = gone(com_absent(t))
        val () = slot_free(pd | @{ok = b, x = s})
        val () = slot_free(pd | @{ok = c, x = v})
        prval () = opt_none{TileGpu(d)}(y)
    in
        false
    end
end

fn tile_free{d:addr}{n:int}(pd: !dev_v(d, n) >> dev_v(d, n - 3) | t: TileGpu(d)):<!wrt> void = let
    val @{tex = tex, srv = srv, rtv = rtv} = t
    val () = released(com_release(pd | rtv))
    val () = released(com_release(pd | srv))
in
    released(com_release(pd | tex))
end

fun tiles_drain{d:addr}{n:int}{k:nat | k <= TILE_ARR} .<k>. (
    pd: !dev_v(d, n + 3 * k) >> dev_v(d, n) | s: TileSet(d, k)
):<!wrt> void = let
    var sv = s
    val k = tileset_count(sv)
in
    if k > 0 then let
        val () = tile_free(pd | tileset_pop(sv))
    in
        tiles_drain(pd | sv)
    end else
        tileset_free(sv)
end

// --- Aygitin tamami ---
// Zincir en son birakilir: k = 0 oldugu tiptedir.
fn base_free{d,c,s:agz}{t:int}{w,h:int}(
    pd: dev_v(d, 2), pc: ctx_v(c, d, 0, t), ps: chain_v(s, d, 0, w, h) | d: ptr(d), c: ptr(c), s: ptr(s)
):<!wrt> void = let
    prval pd = pd
    val () = released(chain_release(pd, ps | s))
    val () = released(ctx_release(pd, pc | c))
in
    released(dev_release(pd | d))
end

implement gpu_free(g) =
    case+ g of
    | ~GPU_NONE() => ()
    | ~GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            prval pd = pd
            prval ps = ps
            val () = back_free(pd, ps | back)
            val () = dock_free(pd | dock)
            val () = tiles_drain{..}{FIXED_N}(pd | tiles)
            val @{used = _, x = x} = ring
            val () = released(com_release(pd | x))
            val () = pool_free(pd | pool)
            val () = mixes_free(pd | mixes)
            val () = states_free(pd | states)
            val () = shaders_free(pd | shaders)
        in
            base_free(pd, pc, ps | d, c, s)
        end

fn use_ring{d:addr}{c:agz}{u,t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: &Com(d, DkRing(u), 1), stride: &uint, offset: &uint
):<!exn,!ref,!wrt> void = ctx_ring(cio, pc, view@x | c, 0u, 1u, addr@x, stride, offset)

// Hic degismeyen baglam durumu.
fn bind_fixed{d:addr}{c:agz}{u,t:int}(
    cio: !WIN_IO(0), pc: !ctx_v(c, d, 0, t) | c: ptr(c), shaders: &Shaders(d), states: &States(d), ring: &Slot(d, DkRing(u), 1)
):<!exn,!ref,!wrt> void = let
    var stride: uint = VERT_BYTES
    var offset: uint = 0u
    val () = ctx_layout(cio, pc | c, shaders.layout.x)
    val () = ctx_topology(cio, pc | c, TRIANGLE_LIST)
    val () = ctx_vs(cio, pc | c, shaders.vertex.x, the_null_ptr, 0u)
    val () = ctx_raster(cio, pc | c, states.raster.x)
in
    use_ring(cio, pc | c, ring.x, stride, offset)
end

fn pool_ok{d:addr}{a,b,c,e,f:nat | a <= 1; b <= 1; c <= 1; e <= 1; f <= 1}(
    y: &PoolAt(d, a, b, c, e, f)
):<> bool(a + b + c + e + f == 5) =
    if y.at0.ok then (if y.at1.ok then (if y.at2.ok then (if y.at3.ok then y.scratch.ok else false) else false) else false) else false

fn shaders_ok{d:addr}{a,b,c,e:nat | a <= 1; b <= 1; c <= 1; e <= 1}(y: &ShadersAt(d, a, b, c, e)):<> bool(a + b + c + e == 4) =
    if y.vertex.ok then (if y.flat.ok then (if y.textured.ok then y.layout.ok else false) else false) else false

fn states_ok{d:addr}{a,b,c:nat | a <= 1; b <= 1; c <= 1}(y: &StatesAt(d, a, b, c)):<> bool(a + b + c == 3) =
    if y.raster.ok then (if y.smooth.ok then y.sharp.ok else false) else false

fn mixes_ok{d:addr}{a,b,c,e:nat | a <= 1; b <= 1; c <= 1; e <= 1}(y: &MixesAt(d, a, b, c, e)):<> bool(a + b + c + e == 4) =
    if y.over.ok then (if y.erase.ok then (if y.onto.ok then y.straight.ok else false) else false) else false

fn fault_of(shaders: bool, objects: bool):<> DxFault =
    if shaders then (if objects then DxNoPool() else DxNoObject()) else DxNoShader()

fn both{a,b:bool}(a: bool(a), b: bool(b)):<> bool(a && b) = if a then b else false

// Butun gruplar denenir; hepsi tamsa durum kurulur, degilse ayni birakma islevleri geri alir.
implement gpu_build{d,c,s}(cio, pd, pc, ps | d, c, s) = let
    prval pd = pd
    prval pc = pc
    prval ps = ps
    var shaders = shaders_make(cio, pd | d)
    var states = states_make(cio, pd | d)
    var mixes = mixes_make(cio, pd | d)
    var ring = ring_make(cio, pd | d)
    var pool = pool_make(cio, pd | d)
    val a = shaders_ok(shaders)
    val b = states_ok(states)
    val e = mixes_ok(mixes)
    val f = pool_ok(pool)
    val g = both(b, both(e, ring.ok))
in
    if both(a, both(g, f)) then let
        val () = bind_fixed(cio, pc | c, shaders, states, ring)
        var last: int = 0
        val back = back_make(cio, pd, ps | d, s, last)
        val dock = dock_make(cio, pd | d, 1, 1, last)
        val @{ok = _, x = x} = ring
    in
        BuiltOk(GPU_ON(
            pd, pc, ps | d, c, s, shaders, states, mixes, pool, @{used = RING_N, x = x}, tileset_new(), 1, 1, back, dock
        ))
    end else let
        val () = pool_free(pd | pool)
        val () = slot_free(pd | ring)
        val () = mixes_free(pd | mixes)
        val () = states_free(pd | states)
        val () = shaders_free(pd | shaders)
        val () = base_free(pd, pc, ps | d, c, s)
    in
        BuiltNot(fault_of(a, g))
    end
end
