// src/gfx_cpu/cpu_store.dats
// CPU arka ucunun kabugu (yuz: gfx/gfx.sats): bellegin sahibi ve saf muhasebenin (gfx_cpu/scene_pure) cagrilari. Burada
// hesap yoktur (M008).
//
// Kosarken bellek isteyen iki islev buradadir: tiles_fill (yedek tile'lar ve geri al parcalari), surf_fit (pencere goruntusu);
// ucuncusu canvas/dab_surface.dats undo_page'dir (geri al parcasinin isaret sayfasi). Hepsi MEM_IO ister; NULL donus tipte sifir ogeli dizidir (mem.sats PxGot) ve burada birakilip
// sonuca cevrilir: surec durmaz.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "win/image_box.sats"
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
    SURF(d, image_px_calloc(n, sizeof<WinPixel>), image_px_calloc(n, sizeof<WinPixel>))
end

// Ilk parca bastan vardir: bellek sonra yetmezse geri al halkasi en az bu yuvalarda sarar.
implement gfx_undo_new() = let
    val u = tiles_new(UNDO_CHUNKS)
    val () = tiles_push(u, tile_px_calloc(i2sz(TILE_N), sizeof<TilePixel>))
in
    u
end

implement gfx_undo_free(u) = tiles_free(u)

implement gfx_new() =
    GFX_BOX(@{
        tiles = cells_calloc(i2sz(TILE_ARR), sizeof<TileCell>),
        spare = tiles_new(SPARE_N),
        dirt = arrayptr_make_elt<BlockRange>(i2sz(TILE_ARR), blocks_none()),
        ents = arrayptr_make_elt<DrawEnt>(i2sz(TILE_ARR), ent_none()),
        line = tile_px_calloc(i2sz(LINE_N), sizeof<TilePixel>),
        surf = surf_new(),
        sc = scene_none()
    })

implement gfx_free(g) = let
    val+ ~GFX_BOX(r) = g
    val () = cells_free(r.tiles, TILE_ARR)
    val () = tiles_free(r.spare)
    val () = arrayptr_free(r.dirt)
    val () = arrayptr_free(r.ents)
    val () = arrayptr_free(r.line)
    val+ ~SURF(_, frame, dock) = r.surf
    val () = arrayptr_free(frame)
in
    arrayptr_free(dock)
end

implement gfx_init(gio | g) = ()

// --- Kosarken istenen bellek ---
// Yigin n diziye tamamlanir. Donus TIPTE dizi sayisina baglidir: true ise n dizi elde demektir. Olcu c - k.
fun tiles_fill{c,n,k:nat | n <= c; k <= c} .<c-k>. (
    mio: !MEM_IO | s: !Tiles(c, k) >> Tiles(c, j),
    n: int(n)
):<!exn,!ref,!wrt> #[j:int | k <= j; j <= c] bool(j >= n) = let
    val k = tiles_count(s)
in
    if k < n then let
        val t = tile_px_try(mio | i2sz(TILE_N), sizeof<TilePixel>)
    in
        if px_here(t) then let
            val () = tiles_push(s, t)
        in
            tiles_fill(mio | s, n)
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
    val ok = tiles_fill(mio | s, n)
    val () = r.spare := s
    prval () = fold@(g)
in
    ok
end

implement gfx_tile_create(mio, gio | t, need, g) = let
    val+ @GFX_BOX(r) = g
    val s = r.spare
in
    if tiles_fill(mio | s, need) then let
        val () = cell_put(r.tiles, t, tiles_pop(s))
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

// Tavan (chunk_allowed) asilmadikca parca istenir.
implement gfx_undo_fit(mio, gio | u, n) =
    if tiles_have(u, n) then
        true
    else if chunk_allowed(n) then
        tiles_fill(mio | u, n)
    else
        false

// Goruntu ve dock yedegi birlikte degisir: ikisi de gelmeden eskisine dokunulmaz.
fn surf_fit{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    mio: !MEM_IO | r: &GfxRec,
    d: ImageDim(w, h, n),
    n: size_t(n)
):<!exn,!ref,!wrt> bool = let
    val frame = image_px_try(mio | n, sizeof<WinPixel>)
    val dock = image_px_try(mio | n, sizeof<WinPixel>)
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

implement gfx_patch_save(gio | p, u, g) = let
    val+ @GFX_BOX(r) = g
    val () = pool_patch_save(r, u, p)
    prval () = fold@(g)
in
    ()
end

implement gfx_patch_swap(gio | p, u, g) = let
    val+ @GFX_BOX(r) = g
    val () = pool_patch_swap(r, u, p)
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
