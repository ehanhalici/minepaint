// src/gfx_cpu/cpu_store.dats
// CPU arka ucunun kabugu (yuz: gfx/gfx.sats): bellegin sahibi ve saf muhasebenin (gfx_cpu/scene_pure) cagrilari. Burada
// hesap yoktur (M008).
//
// Kosarken bellek isteyen uc islev buradadir: spare_fill (tile), undo_chunk (geri al parcasi), surf_fit (pencere goruntusu);
// dorduncusu canvas/dab_surface.dats undo_page'dir (geri al parcasinin isaret sayfasi). Hepsi MEM_IO ister; NULL donus tipte sifir ogeli dizidir (mem.sats PxGot) ve burada birakilip
// sonuca cevrilir: surec durmaz.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "x11/image_box.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/mem.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_state.sats"
staload "gfx_cpu/scene_pure.sats"
staload "gfx_cpu/spare_pure.sats"
staload "gfx_cpu/surf_pure.sats"
staload "gfx_cpu/patch_kern_pure.sats"
staload "sys/mem_io.sats"

// --- Baslangic (gfx_new: bir kez) ---
// Ilk goruntu 1 x 1'dir: boyutu ilk kare gfx_resize ile kurar.
fn surf_new():<!wrt> Surf = let
    val @(d, n) = dim_of(1, 1)
in
    SURF(d, image_px_calloc(n, sizeof<XPixel>), image_px_calloc(n, sizeof<XPixel>))
end

// Ilk parca bastan vardir: bellek sonra yetmezse geri al halkasi en az bu yuvalarda sarar.
fn undo_new():<!wrt> arrayptr(TileCell, UNDO_CHUNKS) = let
    val cs = cells_calloc(i2sz(UNDO_CHUNKS), sizeof<TileCell>)
    val () = cell_put(cs, 0, tile_px_calloc(i2sz(TILE_N), sizeof<TilePixel>))
in
    cs
end

implement gfx_new() =
    GFX_BOX(@{
        tiles = cells_calloc(i2sz(TILE_ARR), sizeof<TileCell>),
        spare = spare_new(),
        dirt = arrayptr_make_elt<BlockRange>(i2sz(TILE_ARR), blocks_none()),
        undo = undo_new(),
        ents = arrayptr_make_elt<DrawEnt>(i2sz(TILE_ARR), ent_none()),
        line = tile_px_calloc(i2sz(LINE_N), sizeof<TilePixel>),
        surf = surf_new(),
        sc = scene_none()
    })

implement gfx_free(g) = let
    val+ ~GFX_BOX(r) = g
    val () = cells_free(r.tiles, TILE_ARR)
    val () = spare_free(r.spare)
    val () = arrayptr_free(r.dirt)
    val () = cells_free(r.undo, UNDO_CHUNKS)
    val () = arrayptr_free(r.ents)
    val () = arrayptr_free(r.line)
    val+ ~SURF(_, frame, dock) = r.surf
    val () = arrayptr_free(frame)
in
    arrayptr_free(dock)
end

implement gfx_init(gio | g) = ()

// --- Kosarken istenen bellek ---
// Yedek n tile'a tamamlanir. Donus TIPTE yedek sayisina baglidir: true ise n tile elde demektir. Olcu SPARE_N - k.
fun spare_fill{n:nat | n <= SPARE_N}{k:nat | k <= SPARE_N} .<SPARE_N-k>. (
    mio: !MEM_IO | s: !Spare(k) >> Spare(j),
    n: int(n)
):<!exn,!ref,!wrt> #[j:int | k <= j; j <= SPARE_N] bool(j >= n) = let
    val k = spare_count(s)
in
    if k < n then let
        val t = tile_px_try(mio | i2sz(TILE_N), sizeof<TilePixel>)
    in
        if px_here(t) then let
            val () = spare_push(s, t)
        in
            spare_fill(mio | s, n)
        end else let
            val () = arrayptr_free(t)
        in
            false
        end
    end else
        true
end

implement gfx_tile_reserve(mio, gio | n, g) = let
    val+ @GFX_BOX(r) = g
    val s = r.spare
    val ok = spare_fill(mio | s, n)
    val () = r.spare := s
    prval () = fold@(g)
in
    ok
end

implement gfx_tile_create(mio, gio | t, need, g) = let
    val+ @GFX_BOX(r) = g
    val s = r.spare
in
    if spare_fill(mio | s, need) then let
        val () = cell_put(r.tiles, t, spare_pop(s))
        val () = r.spare := s
        prval () = fold@(g)
    in
        true
    end else let
        val () = r.spare := s
        prval () = fold@(g)
    in
        false
    end
end

// Parca k (yamalar [256 k, 256 k + 256)): tavanin altindaysa istenir.
fn undo_chunk{k:nat | k < UNDO_CHUNKS}(
    mio: !MEM_IO | cs: !arrayptr(TileCell, UNDO_CHUNKS),
    k: int(k)
):<!exn,!ref,!wrt> bool =
    if chunk_allowed(k) then let
        val t = tile_px_try(mio | i2sz(TILE_N), sizeof<TilePixel>)
        val ok = px_here(t)
        val () = cell_put(cs, k, t)
    in
        ok
    end else
        false

implement gfx_undo_grow(mio, gio | k, g) = let
    val+ @GFX_BOX(r) = g
    val ok = undo_chunk(mio | r.undo, k)
    prval () = fold@(g)
in
    ok
end

// Goruntu ve dock yedegi birlikte degisir: ikisi de gelmeden eskisine dokunulmaz.
fn surf_fit{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    mio: !MEM_IO | r: &GfxRec,
    d: ImageDim(w, h, n),
    n: size_t(n)
):<!exn,!ref,!wrt> bool = let
    val frame = image_px_try(mio | n, sizeof<XPixel>)
    val dock = image_px_try(mio | n, sizeof<XPixel>)
in
    if px_here(frame) then
        if px_here(dock) then let
            val () = scene_surf_put(r, d, frame, dock)
        in
            true
        end else let
            val () = arrayptr_free(frame)
            val () = arrayptr_free(dock)
        in
            false
        end
    else let
        val () = arrayptr_free(frame)
        val () = arrayptr_free(dock)
    in
        false
    end
end

implement gfx_resize(mio, gio | w, h, g) = let
    val+ @GFX_BOX(r) = g
    val @(d, n) = dim_of(w, h)
    val fate = (
        if scene_surf_is(r, d) then
            SurfaceReady()
        else if surf_fit(mio | r, d, n) then
            SurfaceReady()
        else if scene_surf_short(r) then
            SurfaceShort()
        else
            SurfaceStillShort()
    ): SurfaceFate
    prval () = fold@(g)
in
    fate
end

implement gfx_dab(gio | t, tx, ty, cmd, br, g) = let
    val+ @GFX_BOX(r) = g
    val () = pool_dab(r, t, tx, ty, cmd, br)
    prval () = fold@(g)
in
    ()
end

implement gfx_patch_save(gio | p, g) = let
    val+ @GFX_BOX(r) = g
    val () = pool_patch_save(r, p)
    prval () = fold@(g)
in
    ()
end

implement gfx_patch_swap(gio | p, g) = let
    val+ @GFX_BOX(r) = g
    val () = pool_patch_swap(r, p)
    prval () = fold@(g)
in
    ()
end

// --- Tuval gecisi: liste toplanir, birlestirme arayuz gecisinin basindadir (scene_compose) ---
implement gfx_canvas_begin(gio | v, g) = let
    val+ @GFX_BOX(r) = g
    val () = scene_open(r, v)
    prval () = fold@(g)
in
    ()
end

implement gfx_canvas_end(gio | g) = ()

// Denklem tipte tektir (BlendEq(TILE_ENC, ENC_OPAQUE) = BlendPremulOnto): frame_pure.sats tile_onto.
implement gfx_tiles_begin(gio | eq, g) = ()

implement gfx_tiles_end(gio | g) = ()

implement gfx_tile_draw(gio | t, q, v, g) = let
    val+ @GFX_BOX(r) = g
    val () = scene_tile(r, t, q)
    prval () = fold@(g)
in
    ()
end

// --- Arayuz gecisi ---
implement gfx_ui_begin(gio | v, g) = let
    val+ @GFX_BOX(r) = g
    val () = scene_compose(r, v)
    prval () = fold@(g)
in
    ()
end

implement gfx_ui_cmd(gio | c, g) = let
    val+ @GFX_BOX(r) = g
    val () = scene_ui(r, c)
    prval () = fold@(g)
in
    ()
end

implement gfx_dock_capture(gio | d, g) = let
    val+ @GFX_BOX(r) = g
    val () = scene_dock_save(r, d)
    prval () = fold@(g)
in
    ()
end

implement gfx_expose(gio | g) = let
    val+ @GFX_BOX(r) = g
    val () = scene_expose(r)
    prval () = fold@(g)
in
    ()
end
