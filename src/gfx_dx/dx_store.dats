// src/gfx_dx/dx_store.dats
// Direct3D 11 arka ucunun kabugu (yuz: gfx/gfx.sats): tile, dab, geri al, tuval, arayuz ve goruntu boyutu. Kararlar, koseler ve
// kopya bolgeleri saf dosyalardadir (vert_pure, patch_pure, fate_pure, mix_pure); burada yalniz cagrilar siralanir (M008).
//
// Her cizim kendi durumunu kurar (hedef, gorunum, karisim, golgelendirici): kareler arasinda ezberlenen baglam durumu
// yoktur. Hedef dokudan ONCE baglanir: Direct3D hedef olan dokuyu okuma yerinden kendisi cozer.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/bounded_uint.hats"
staload "sys/units.sats"
staload "sys/mem_io.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "gfx_state.sats"
staload "gfx_dx/d3d.sats"
staload "gfx_dx/mix_pure.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/patch_pure.sats"
staload "gfx_dx/fate_pure.sats"
staload "gfx_dx/tiles.sats"
staload "gfx_dx/gpu.sats"
staload "gfx_dx/frame.sats"

implement gfx_new() =
    GFX_BOX(@{
        gpu = GPU_NONE(),
        marks = arrayptr_make_elt<TileMark>(i2sz(TILE_ARR), 0),
        verts = verts_new(),
        n = 0,
        pen = tri_none(),
        port = port_window(0, 0),
        dock = dock_none(),
        health = health_new()
    })

// Aygit acilisi gfx_win_open'dadir; durum gfx_win_attach ile dolar.
implement gfx_init(gio | g) = ()

implement gfx_free(g) = let
    val+ ~GFX_BOX(gs) = g
    val () = gpu_free(gs.gpu)
    val () = arrayptr_free(gs.marks)
in
    arrayptr_free(gs.verts)
end

fn note(r: &GfxRec >> _, last: int):<!wrt> void = r.health := health_after(r.health, last)

// --- Kose halkasi ---
// Ilk n kose halkaya kopyalanir ve cizilir. Donus: eslemenin HRESULT'u; esleme olmazsa cizim yoktur.
fn draw_room{d:addr}{c:agz}{u:nat | u <= RING_N}{n:nat | n <= BATCH_N}{mode,v:int | map_from(mode, u, v); v + n <= RING_N; v >= 0}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, 1) |
    c: ptr(c), ring: &RingBox(d, u) >> RingBox(d, z), vs: !Verts, n: int(n), mode: int(mode), v: int(v)
):<!exn,!ref,!wrt> #[z:nat | z <= RING_N] int = let
    var m: Mapped(null)?
    val (pf | r) = ring_map(gio, pc | c, ring.x, 0u, mode, 0u, m)
in
    if hr_ok(r) then let
        prval Some_v(@(pk, room)) = pf
        prval @(pw, rest) = array_v_split_at(room | i2sz(n))
        val () = verts_copy(pw | vs, ptr_add<Vert>(m.pData, v), n)
        val (ink | ()) = ring_unmap(gio, pc, pk, pw, rest | c, ring.x, 0u)
        val () = ring.used := ring_after(v, n)
        val () = ctx_draw(gio, pc, ink | c, g1int2uint_int_uint(n), g1int2uint_int_uint(v))
    in
        r
    end else let
        prval None_v() = pf
    in
        r
    end
end

fn draw_verts{d:addr}{c:agz}{u:nat | u <= RING_N}{n:nat | n <= BATCH_N}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, 1) | c: ptr(c), ring: &RingBox(d, u) >> RingBox(d, z), vs: !Verts, n: int(n)
):<!exn,!ref,!wrt> #[z:nat | z <= RING_N] int = let
    val @(mode, v) = ring_plan(ring.used, n)
in
    draw_room(gio, pc | c, ring, vs, n, mode, v)
end

// --- Cizim durumu ---
fn onto_tile{d:addr}{c:agz}{t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) >> ctx_v(c, d, 0, 1) | c: ptr(c), x: &Com(d, DkRtv, 1)
):<!exn,!ref,!wrt> void = ctx_target(gio, pc, view@x | c, 1u, addr@x, the_null_ptr)

fn onto_window{d,s:addr}{c:agz}{t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) >> ctx_v(c, d, 0, 1) | c: ptr(c), x: &BackView(d, s, 1)
):<!exn,!ref,!wrt> void = ctx_target_back(gio, pc, view@x | c, 1u, addr@x, the_null_ptr)

// Nesne ile denklemin numarasi ayni olmak zorundadir (tipte): kaynak kodlamasi baska denklem buradan gecemez.
fn bind_mix{d:addr}{c:agz}{i,s,e,t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), x: !Com(d, DkBlend(i), 1), m: Mix(i, s, e)
):<!exn,!ref,!wrt> void = ctx_blend(gio, pc | c, x, the_null_ptr, SAMPLES_ALL)

fn use_mix{d:addr}{c:agz}{i,s,e,t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), mixes: &Mixes(d), m: Mix(i, s, e)
):<!exn,!ref,!wrt> void =
    case+ m of
    | MixOver() => bind_mix(gio, pc | c, mixes.over.x, m)
    | MixErase() => bind_mix(gio, pc | c, mixes.erase.x, m)
    | MixOnto() => bind_mix(gio, pc | c, mixes.onto.x, m)
    | MixStraight() => bind_mix(gio, pc | c, mixes.straight.x, m)

fn use_port{d:addr}{c:agz}{t:int}(gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), f: PortF):<!exn,!ref,!wrt> void = let
    var p: Port
    val () = p.TopLeftX := f.x
    val () = p.TopLeftY := f.y
    val () = p.Width := f.w
    val () = p.Height := f.h
    val () = p.MinDepth := 0.0f
    val () = p.MaxDepth := 1.0f
in
    ctx_port(gio, pc | c, 1u, p)
end

fn use_flat{d:addr}{c:agz}{t:int}(gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), y: &Shaders(d)):<!exn,!ref,!wrt> void =
    ctx_ps(gio, pc | c, y.flat.x, the_null_ptr, 0u)

fn use_texture{d:addr}{c:agz}{t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), y: &Shaders(d), smp: &Com(d, DkSampler, 1), srv: &Com(d, DkSrv, 1)
):<!exn,!ref,!wrt> void = let
    val () = ctx_ps(gio, pc | c, y.textured.x, the_null_ptr, 0u)
    val () = ctx_sampler(gio, pc, view@smp | c, 0u, 1u, addr@smp)
in
    ctx_srv(gio, pc, view@srv | c, 0u, 1u, addr@srv)
end

fn clear_rgba(r: float, g: float, b: float, a: float, y: &(@[float][4])? >> @[float][4]):<!wrt> void = let
    val () = array_initize_elt<float>(y, i2sz(4), r)
    val () = y.[1] := g
    val () = y.[2] := b
in
    y.[3] := a
end

// --- Tile'lar ---
// Tile'lar ekran kartindadir: yedek tutulmaz.
implement gfx_tile_reserve(mio, gio | n, g) = true

// Yeni doku saydama temizlenir. mark: yigindaki yeri + 1; 0: kurulamadi.
fn gpu_tile(mio: !MEM_IO, gio: !GFX_IO | gpu: !GpuSlot, last: &int >> _):<!exn,!ref,!wrt> TileMark =
    case+ gpu of
    | GPU_NONE() => 0
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) =>
        if tiles_room(tiles) then let
            var y: TileGpu(null)?
            val ok = tile_make(mio, gio, pd | d, y, last)
        in
            if ok then let
                prval () = opt_unsome(y)
                var rgba: @[float][4]
                val () = clear_rgba(0.0f, 0.0f, 0.0f, 0.0f, rgba)
                val () = ctx_clear(gio, pc | c, y.rtv, rgba)
                val () = tileset_push(tiles, y)
                val k = tileset_count(tiles)
                prval () = fold@(gpu)
            in
                k
            end else let
                prval () = opt_unnone(y)
                prval () = fold@(gpu)
            in
                0
            end
        end else let
            prval () = fold@(gpu)
        in
            0
        end

implement gfx_tile_create(mio, gio | t, need, g) = let
    val+ @GFX_BOX(gs) = g
    var last: int = 0
    val lost = health_lost(gs.health)
    val mark = (if lost then 0 else gpu_tile(mio, gio | gs.gpu, last)): TileMark
    val () = note(gs, last)
    val ok = tile_made(mark)
    val () = if ok then arrayptr_set_at(gs.marks, t, mark)
    prval () = fold@(g)
in
    ok
end

// --- Dab ---
fn gpu_dab{i,s,e:int}{n:nat | n <= BATCH_N}(
    gio: !GFX_IO | gpu: !GpuSlot, marks: !TileMap, t: TileIx, m: Mix(i, s, e), vs: !Verts, n: int(n)
):<!exn,!ref,!wrt> int =
    case+ gpu of
    | GPU_NONE() => 0
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            val i = tile_seek(marks, t, tileset_count(tiles))
        in
            if tile_here(i) then let
                val+ @TILE_SET(full, rest, pfm | p, _) = tiles
                val (at, put | q) = tileset_at(full | p, i)
                val () = onto_tile(gio, pc | c, q->rtv)
                prval () = full := put(at)
                prval () = fold@(tiles)
                val () = use_port(gio, pc | c, port_tile())
                val () = use_mix(gio, pc | c, mixes, m)
                val () = use_flat(gio, pc | c, shaders)
                val r = draw_verts(gio, pc | c, ring, vs, n)
                prval () = fold@(gpu)
            in
                r
            end else let
                prval () = fold@(gpu)
            in
                0
            end
        end

// Yelpaze br'nin disina yazmaz (dab_blocks'un ispati).
implement gfx_dab(gio | t, tx, ty, cmd, br, g) = let
    val+ @GFX_BOX(gs) = g
    val n = dab_verts(gs.verts, cmd, tx, ty)
    val last = gpu_dab(gio | gs.gpu, gs.marks, t, mix_of(dab_blend(cmd.mode)), gs.verts, n)
    val () = note(gs, last)
    prval () = fold@(g)
in
    ()
end

// --- Geri al bloklari ---
// [x0, x1) x [y0, y1) -> (dx, dy).
fn copy_rect{d:addr}{c:agz}{t,sw,sh,dw,dh,x0,y0,x1,y1,dx,dy:int | copy_in(sw, sh, dw, dh, x0, y0, x1, y1, dx, dy)}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), dst: !Com(d, DkTex(dw, dh), 1), dx: uint(dx), dy: uint(dy),
    src: !Com(d, DkTex(sw, sh), 1), x0: uint(x0), y0: uint(y0), x1: uint(x1), y1: uint(y1)
):<!exn,!ref,!wrt> void = let
    var b: Box(x0, y0, x1, y1)
    val () = b.left := x0
    val () = b.top := y0
    val () = b.front := 0u
    val () = b.right := x1
    val () = b.bottom := y1
    val () = b.back := 1u
in
    ctx_copy(gio, pc | c, dst, 0u, dx, dy, 0u, src, 0u, b)
end

// 64 x 64 blok: kaynaktaki kosesi (sx, sy), hedefteki kosesi (dx, dy); ikisi de tipte kendi dokusunun icindedir.
fn copy_patch{d:addr}{c:agz}{t:int}{dw,dh,sw,sh:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) |
    c: ptr(c), dst: !Com(d, DkTex(dw, dh), 1), dx: Corner(dw), dy: Corner(dh), src: !Com(d, DkTex(sw, sh), 1), sx: Corner(sw), sy: Corner(sh)
):<!exn,!ref,!wrt> void = let
    val @{lo = x, hi = _} = dx
    val @{lo = y, hi = _} = dy
    val @{lo = x0, hi = x1} = sx
    val @{lo = y0, hi = y1} = sy
in
    copy_rect(gio, pc | c, dst, x, y, src, x0, y0, x1, y1)
end

// Tile blogu -> atlas yuvasi.
fn atlas_put{d:addr}{c:agz}{t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), pool: &Pool(d), k: AtlasIx, q: Spot, tex: !Com(d, DkTex(TILE_SIDE, TILE_SIDE), 1)
):<!exn,!ref,!wrt> void =
    case+ k of
    | 0 => copy_patch(gio, pc | c, pool.at0.x, q.ax, q.ay, tex, q.tx, q.ty)
    | 1 => copy_patch(gio, pc | c, pool.at1.x, q.ax, q.ay, tex, q.tx, q.ty)
    | 2 => copy_patch(gio, pc | c, pool.at2.x, q.ax, q.ay, tex, q.tx, q.ty)
    | 3 => copy_patch(gio, pc | c, pool.at3.x, q.ax, q.ay, tex, q.tx, q.ty)

// Karalama -> atlas yuvasi.
fn atlas_back{d:addr}{c:agz}{t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), pool: &Pool(d), k: AtlasIx, q: Spot
):<!exn,!ref,!wrt> void =
    case+ k of
    | 0 => copy_patch(gio, pc | c, pool.at0.x, q.ax, q.ay, pool.scratch.x, corner_first(), corner_first())
    | 1 => copy_patch(gio, pc | c, pool.at1.x, q.ax, q.ay, pool.scratch.x, corner_first(), corner_first())
    | 2 => copy_patch(gio, pc | c, pool.at2.x, q.ax, q.ay, pool.scratch.x, corner_first(), corner_first())
    | 3 => copy_patch(gio, pc | c, pool.at3.x, q.ax, q.ay, pool.scratch.x, corner_first(), corner_first())

// Atlas yuvasi -> tile blogu.
fn atlas_get{d:addr}{c:agz}{t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), pool: &Pool(d), k: AtlasIx, q: Spot, tex: !Com(d, DkTex(TILE_SIDE, TILE_SIDE), 1)
):<!exn,!ref,!wrt> void =
    case+ k of
    | 0 => copy_patch(gio, pc | c, tex, q.tx, q.ty, pool.at0.x, q.ax, q.ay)
    | 1 => copy_patch(gio, pc | c, tex, q.tx, q.ty, pool.at1.x, q.ax, q.ay)
    | 2 => copy_patch(gio, pc | c, tex, q.tx, q.ty, pool.at2.x, q.ax, q.ay)
    | 3 => copy_patch(gio, pc | c, tex, q.tx, q.ty, pool.at3.x, q.ax, q.ay)

// Tile blogu -> karalama, atlas yuvasi -> tile blogu, karalama -> atlas yuvasi.
fn atlas_swap{d:addr}{c:agz}{t:int}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), pool: &Pool(d), k: AtlasIx, q: Spot, tex: !Com(d, DkTex(TILE_SIDE, TILE_SIDE), 1)
):<!exn,!ref,!wrt> void = let
    val () = copy_patch(gio, pc | c, pool.scratch.x, corner_first(), corner_first(), tex, q.tx, q.ty)
    val () = atlas_get(gio, pc | c, pool, k, q, tex)
in
    atlas_back(gio, pc | c, pool, k, q)
end

fn gpu_patch{j:int}(gio: !GFX_IO | gpu: !GpuSlot, marks: !TileMap, p: PatchIn(j), swap: bool):<!exn,!ref,!wrt> void =
    case+ gpu of
    | GPU_NONE() => ()
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            val i = tile_seek(marks, p.tile, tileset_count(tiles))
        in
            if tile_here(i) then let
                val+ @TILE_SET(full, rest, pfm | l, _) = tiles
                val (at, put | q) = tileset_at(full | l, i)
                val () =
                    if swap then
                        atlas_swap(gio, pc | c, pool, p.atlas, patch_spot{j}(p), q->tex)
                    else
                        atlas_put(gio, pc | c, pool, p.atlas, patch_spot{j}(p), q->tex)
                prval () = full := put(at)
                prval () = fold@(tiles)
                prval () = fold@(gpu)
            in
            end else let
                prval () = fold@(gpu)
            in
            end
        end

implement gfx_undo_new() = UNDO_DX()

implement gfx_undo_free(u) = let
    val+ ~UNDO_DX() = u
in
    ()
end

implement gfx_undo_fit(mio, gio | u, n) = let
    val+ UNDO_DX() = u
in
    true
end

implement gfx_patch_save{j}(gio | p, u, g) = let
    val+ @GFX_BOX(gs) = g
    val () = gpu_patch{j}(gio | gs.gpu, gs.marks, p, false)
    prval () = fold@(g)
in
    ()
end

implement gfx_patch_swap{j}(gio | p, u, g) = let
    val+ @GFX_BOX(gs) = g
    val () = gpu_patch{j}(gio | gs.gpu, gs.marks, p, true)
    prval () = fold@(g)
in
    ()
end

// --- Tuval gecisi ---
fn gpu_clear(gio: !GFX_IO | gpu: !GpuSlot, v: CanvasView):<!exn,!ref,!wrt> void =
    case+ gpu of
    | GPU_NONE() => ()
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            val () =
                if back.view.ok then let
                    var rgba: @[float][4]
                    val () = clear_rgba(v.bg_r, v.bg_g, v.bg_b, 1.0f, rgba)
                in
                    ctx_clear_back(gio, pc | c, back.view.x, rgba)
                end
            prval () = fold@(gpu)
        in
        end

implement gfx_canvas_begin(gio | v, g) = let
    val+ @GFX_BOX(gs) = g
    val () = gs.port := port_canvas(v)
    val () = gpu_clear(gio | gs.gpu, v)
    prval () = fold@(g)
in
    ()
end

implement gfx_canvas_end(gio | g) = ()

fn gpu_tile_draw{i,s,e:int}{n:nat | n <= BATCH_N}(
    gio: !GFX_IO | gpu: !GpuSlot, marks: !TileMap, t: TileIx, f: PortF, m: Mix(i, s, e), vs: !Verts, n: int(n)
):<!exn,!ref,!wrt> int =
    case+ gpu of
    | GPU_NONE() => 0
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            val i = tile_seek(marks, t, tileset_count(tiles))
        in
            if back.view.ok then
                if tile_here(i) then let
                    val+ @TILE_SET(full, rest, pfm | p, _) = tiles
                    val (at, put | q) = tileset_at(full | p, i)
                    val () = onto_window(gio, pc | c, back.view.x)
                    val () = use_texture(gio, pc | c, shaders, states.smooth.x, q->srv)
                    prval () = full := put(at)
                    prval () = fold@(tiles)
                    val () = use_port(gio, pc | c, f)
                    val () = use_mix(gio, pc | c, mixes, m)
                    val r = draw_verts(gio, pc | c, ring, vs, n)
                    prval () = fold@(gpu)
                in
                    r
                end else let
                    prval () = fold@(gpu)
                in
                    0
                end
            else let
                prval () = fold@(gpu)
            in
                0
            end
        end

// Denklem gecis boyunca aynidir: tipte (TILE_ENC, ENC_OPAQUE) ciftinin tek kurucusu BlendPremulOnto'dur ve her tile onunla
// cizilir (gfx_tile_draw).
implement gfx_tiles_begin(gio | eq, g) = let
    val+ BlendPremulOnto() = eq
in
    ()
end

implement gfx_tiles_end(gio | g) = ()

implement gfx_tile_draw(gio | t, q, v, g) = let
    val+ @GFX_BOX(gs) = g
    val n = tile_verts(gs.verts, v, q)
    val last = gpu_tile_draw(gio | gs.gpu, gs.marks, t, gs.port, mix_of(BlendPremulOnto()), gs.verts, n)
    val () = note(gs, last)
    prval () = fold@(g)
in
    ()
end

// --- Arayuz gecisi ---
// Yedegin dokusu calisan aygitta hep vardir (yalniz 1 x 1 acilis yedegi kurulamamis olabilir; ondan cizilmez).
fn use_dock{d:addr}{c:agz}{t:int}{w,h:int}{a,b:nat | a <= 1; b <= 1}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), y: &Shaders(d), q: &States(d), dock: &DockAt(d, w, h, a, b), tex: bool
):<!exn,!ref,!wrt> void =
    if tex then
        if dock.srv.ok then use_texture(gio, pc | c, y, q.sharp.x, dock.srv.x) else use_flat(gio, pc | c, y)
    else
        use_flat(gio, pc | c, y)

// Kaynak duz alfadir; hedef pencere. Dock yedegi acikken doku en yakin texelle okunur.
fn gpu_ui{n:nat | n <= BATCH_N}(
    gio: !GFX_IO | gpu: !GpuSlot, f: PortF, tex: bool, vs: !Verts, n: int(n)
):<!exn,!ref,!wrt> int =
    case+ gpu of
    | GPU_NONE() => 0
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) =>
        if back.view.ok then let
            val () = onto_window(gio, pc | c, back.view.x)
            val () = use_port(gio, pc | c, f)
            val () = use_mix(gio, pc | c, mixes, mix_of(BlendStraightOnto()))
            val () = use_dock(gio, pc | c, shaders, states, dock, tex)
            val r = draw_verts(gio, pc | c, ring, vs, n)
            prval () = fold@(gpu)
        in
            r
        end else let
            prval () = fold@(gpu)
        in
            0
        end

fn ui_draw{n:nat | n <= BATCH_N}(gio: !GFX_IO | r: &GfxRec >> _, tex: bool, n: int(n)):<!exn,!ref,!wrt> void =
    if verts_any(n) then let
        val last = gpu_ui(gio | r.gpu, r.port, tex, r.verts, n)
    in
        note(r, last)
    end

implement frame_flush(gio | r) = let
    val tex = r.pen.tex
    val n = r.n
    val () = ui_draw(gio | r, tex, n)
in
    r.n := 0
end

fn gpu_size(gpu: !GpuSlot):<> @(int, int) =
    case+ gpu of
    | GPU_NONE() => @(0, 0)
    | @GPU_ON(_, _, _ | _, _, _, _, _, _, _, _, _, w, h, _, _) => let
            val z = @(w, h): @(int, int)
            prval () = fold@(gpu)
        in
            z
        end

// Arka tampon cizilebilir mi.
fn gpu_seen(gpu: !GpuSlot):<> bool =
    case+ gpu of
    | GPU_NONE() => false
    | @GPU_ON(_, _, _ | _, _, _, _, _, _, _, _, _, _, _, back, _) => let
            val ok = back.view.ok: bool
            prval () = fold@(gpu)
        in
            ok
        end

implement gfx_ui_begin(gio | v, g) = let
    val+ @GFX_BOX(gs) = g
    val @(w, h) = gpu_size(gs.gpu)
    val () = gs.port := port_window(v.w, v.h)
    val () = gs.pen := tri_begin(v, dock_map(gs.dock, w, h))
    val () = gs.n := 0
    prval () = fold@(g)
in
    ()
end

implement gfx_ui_cmd(gio | c, g) = let
    val+ @GFX_BOX(gs) = g
    val k = tri_cmd(gs.pen, gs.verts, gs.n, c)
    val () =
        if k.draw then let
            val () = ui_draw(gio | gs, k.tex, k.m)
        in
            gs.n := 0
        end else
            gs.n := k.m
    prval () = fold@(g)
in
    ()
end

fn copy_dock{d,s:addr}{c:agz}{t:int}{w,h:pos}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | c: ptr(c), dst: !Com(d, DkTex(w, h), 1), src: !BackAt(s, w, h, 1), r: RectIn(w, h)
):<!exn,!ref,!wrt> void = let
    fn go{x0,x1,y1:int | 0 <= x0; x0 < x1; x1 <= w; 0 < y1; y1 <= h}(
        gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) | dst: !Com(d, DkTex(w, h), 1), src: !BackAt(s, w, h, 1), x0: uint(x0), x1: uint(x1), y1: uint(y1)
    ):<!exn,!ref,!wrt> void = let
        var b: Box(x0, 0, x1, y1)
        val () = b.left := x0
        val () = b.top := 0u
        val () = b.front := 0u
        val () = b.right := x1
        val () = b.bottom := y1
        val () = b.back := 1u
    in
        ctx_copy_back(gio, pc | c, dst, 0u, x0, 0u, 0u, src, 0u, b)
    end
in
    go(gio, pc | dst, src, r.x0, r.x1, r.y1)
end

// Arka tamponun dock dikdortgeni yedege, pencerede durdugu yere kopyalanir. Pencerenin alfasi hep 1'dir (mix_pure.sats).
fn gpu_capture(gio: !GFX_IO | gpu: !GpuSlot, q: DockPhys):<!exn,!ref,!wrt> void =
    case+ gpu of
    | GPU_NONE() => ()
    | @GPU_ON{d,c,s}{k}{u}{t}{w,h}(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            var r: RectIn(w, h)?
            val some = dock_rect(q, w, h, r)
            val () =
                if some then let
                    prval () = opt_unsome(r)
                in
                    if back.back.ok then (if dock.tex.ok then copy_dock(gio, pc | c, dock.tex.x, back.back.x, r))
                end else let
                    prval () = opt_unnone(r)
                in
                end
            prval () = fold@(gpu)
        in
        end

implement gfx_dock_capture(gio | d, g) = let
    val+ @GFX_BOX(gs) = g
    val () = frame_flush(gio | gs)
    val () = gpu_capture(gio | gs.gpu, d)
    val () = gs.dock := d
    prval () = fold@(g)
in
    ()
end

// Her kare butun pencereyi yeniden cizer: Expose icin ek is yoktur.
implement gfx_expose(gio | g) = ()

// --- Goruntu boyutu ---
fn dock_ok{d:addr}{w,h:int}{a,b:nat | a <= 1; b <= 1}(y: &DockAt(d, w, h, a, b)):<> bool(a + b == 2) =
    if y.tex.ok then y.srv.ok else false

// Yedegin icerigi yeni boydaki dokuya tasinir: pencere genisleyince soldaki dock'un anahtari degismez, yeniden cizilmez.
fn dock_carry{d:addr}{c:agz}{t:int}{ow,oh,w,h:pos | ow <= SIDE_MAX; oh <= SIDE_MAX; w <= SIDE_MAX; h <= SIDE_MAX}{a,b:nat | a <= 1; b <= 1}(
    gio: !GFX_IO, pc: !ctx_v(c, d, 0, t) |
    c: ptr(c), src: &DockAt(d, ow, oh, a, b), ow: int(ow), oh: int(oh), dst: &DockAt(d, w, h, 1, 1), w: int(w), h: int(h)
):<!exn,!ref,!wrt> void =
    if src.tex.ok then
        copy_rect(gio, pc | c, dst.tex.x, 0u, 0u, src.tex.x, 0u, 0u, side_min(ow, w), side_min(oh, h))

// Once yeni yedek kurulur (kurulamazsa hicbir sey degismez); sonra arka tamponun nesneleri birakilir, zincir boyutlanir ve
// yeni tampon alinir. Zincir boyutlanamazsa eski boyuyla ve eski yedekle kalir. Donus: yeni boyda goruntu var.
fn gpu_resize(mio: !MEM_IO, gio: !GFX_IO | gpu: !GpuSlot, nw: Side, nh: Side, last: &int >> _):<!exn,!ref,!wrt> bool =
    case+ gpu of
    | GPU_NONE() => true
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            var fresh = dock_make(gio, pd | d, nw, nh, last)
        in
            if dock_ok(fresh) then let
                val () = dock_carry(gio, pc | c, dock, w, h, fresh, nw, nh)
                val () = ctx_target_none(gio, pc | c, 0u, the_null_ptr, the_null_ptr)
                val () = back_free(pd, ps | back)
                val r = chain_resize(gio, ps, pc | s, 0u, g1int2uint_int_uint(nw), g1int2uint_int_uint(nh), FMT_RGBA8, 0u)
                val () = last := r
            in
                if hr_ok(r) then let
                    val () = dock_free(pd | dock)
                    val () = dock := fresh
                    val () = w := nw
                    val () = h := nh
                    val () = back := back_make(gio, pd, ps | d, s, last)
                    val ok = back.view.ok
                    prval () = fold@(gpu)
                in
                    ok
                end else let
                    var again: int = 0
                    val () = dock_free(pd | fresh)
                    val () = back := back_make(gio, pd, ps | d, s, again)
                    prval () = fold@(gpu)
                in
                    false
                end
            end else let
                val () = dock_free(pd | fresh)
                prval () = fold@(gpu)
            in
                false
            end
        end

fn fit_short(r: &GfxRec >> _):<!wrt> SurfaceFate = let
    val was = r.health.short
    val () = r.health := health_short(r.health, true)
in
    if was then SurfaceStillShort() else SurfaceShort()
end

fn fit_ready(r: &GfxRec >> _):<!wrt> SurfaceFate = let
    val () = r.health := health_short(r.health, false)
in
    SurfaceReady()
end

// Aygit gittiyse yeniden boyutlandirma denenmez: neden loga bir kez yazilir (gfx_win_fit), cizim cagrilari etkisizdir, cagiran
// SurfaceLost ile duzenli kapanir. Boyutlandirma sirasinda giden aygit da ayni cagrida bildirilir.
fn fit_fate(h: Health, fate: SurfaceFate):<> SurfaceFate = if health_lost(h) then SurfaceLost() else fate

implement gfx_resize(mio, gio | w, h, g) = let
    val+ @GFX_BOX(gs) = g
    val @(ow, oh) = gpu_size(gs.gpu)
    val seen = gpu_seen(gs.gpu)
    val k = fit_plan(ow, oh, w, h, seen, gs.health)
    val fate = (
        case+ k.act of
        | FitKeep() => fit_ready(gs)
        | FitMake() => let
                var last: int = 0
                val ok = gpu_resize(mio, gio | gs.gpu, k.w, k.h, last)
                val () = note(gs, last)
            in
                if ok then fit_ready(gs) else fit_short(gs)
            end
        | FitTooBig() => fit_short(gs)
    ): SurfaceFate
    val last = fit_fate(gs.health, fate)
    prval () = fold@(g)
in
    last
end

// --- Sunma ---
// SyncInterval 0: kare hizini program kendisi tutar (window/events.dats FRAME_SLEEP_USEC); 1, ayni beklemeyi ikinci kez ekler ve
// girdiyi bir tazeleme geciktirirdi. Cevirmeli zincirde bilesimci yalniz bitmis kareyi gosterir: yirtilma olmaz.
fn gpu_present(gio: !GFX_IO | gpu: !GpuSlot):<!exn,!ref,!wrt> int =
    case+ gpu of
    | GPU_NONE() => 0
    | @GPU_ON(pd, pc, ps | d, c, s, shaders, states, mixes, pool, ring, tiles, w, h, back, dock) => let
            val r = chain_present(gio, ps, pc | s, 0u, 0u)
            prval () = fold@(gpu)
        in
            r
        end

implement frame_present(gio | r) = let
    val () = frame_flush(gio | r)
    val last = gpu_present(gio | r.gpu)
in
    note(r, last)
end
