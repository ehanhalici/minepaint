// src/gfx_cpu/cpu_store.dats
// CPU arka ucunun kabugu (yuz: gfx/gfx.sats): bellegin sahibi ve saf muhasebenin (gfx_cpu/scene_pure) cagrilari. Burada
// hesap yoktur (M008).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "x11/image_box.sats"
staload "canvas/layer_box.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/mem.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_state.sats"
staload "gfx_cpu/scene_pure.sats"

// --- Bellek (gfx_new: bir kez; sifir baytlar saydam tile / siyah goruntu pikselidir) ---
fn tile_new():<!wrt> TilePx1024 = tile_px_calloc(i2sz(TILE_N), sizeof<TilePixel>)

// Havuzun yuvalari sirayla kurulur: ilk i yuvanin gorunumu dolu, kalaninki bostur; her yuva tam bir kez yazilir.
fun pool_fill{l:addr}{i:nat | i <= POOL_N} .<POOL_N-i>. (
    done: array_v(TilePx1024, l, i),
    rest: array_v(TilePx1024?, l + i * sizeof(TilePx1024), POOL_N - i) | p: ptr(l + i * sizeof(TilePx1024)),
    i: int(i)
):<!wrt> (array_v(TilePx1024, l, POOL_N) | void) =
    if i < POOL_N then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = ptr_set<TilePx1024>(at | p, tile_new())
    in
        pool_fill(array_v_extend(done, at), rest | ptr_succ<TilePx1024>(p), i + 1)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

// Ters yol: ilk i yuva birakildi.
fun pool_clear{l:addr}{i:nat | i <= POOL_N} .<POOL_N-i>. (
    done: array_v(TilePx1024?, l, i),
    rest: array_v(TilePx1024, l + i * sizeof(TilePx1024), POOL_N - i) | p: ptr(l + i * sizeof(TilePx1024)),
    i: int(i)
):<!wrt> (array_v(TilePx1024?, l, POOL_N) | void) =
    if i < POOL_N then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = arrayptr_free(ptr_get<TilePx1024>(at | p))
    in
        pool_clear(array_v_extend(done, at), rest | ptr_succ<TilePx1024>(p), i + 1)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

fn pool_new():<!wrt> TilePool = let
    val a = arrayptr_make_uninitized<TilePx1024>(i2sz(POOL_N))
    val p = ptrcast(a)
    prval pf = arrayptr_takeout(a)
    val (pf | ()) = pool_fill(array_v_nil(), pf | p, 0)
    prval () = arrayptr_addback(pf | a)
in
    a
end

fn pool_free(a: TilePool):<!wrt> void = let
    val p = ptrcast(a)
    prval pf = arrayptr_takeout(a)
    val (pf | ()) = pool_clear(array_v_nil(), pf | p, 0)
    prval () = arrayptr_addback(pf | a)
in
    arrayptr_free(a)
end

implement gfx_new() =
    GFX_BOX(@{
        tiles = pool_new(),
        hold = tile_new(),
        slot = arrayptr_make_elt<SlotE>(i2sz(TILE_ARR), ~1),
        used = 0,
        dirt = arrayptr_make_elt<BlockRange>(i2sz(POOL_N), blocks_none()),
        undo = tile_px_calloc(i2sz(UNDO_N), sizeof<TilePixel>),
        ents = arrayptr_make_elt<DrawEnt>(i2sz(TILE_ARR), ent_none()),
        line = tile_px_calloc(i2sz(LINE_N), sizeof<TilePixel>),
        frame = image_px_calloc(i2sz(IMAGE_N), sizeof<XPixel>),
        dock = image_px_calloc(i2sz(IMAGE_N), sizeof<XPixel>),
        sc = scene_none()
    })

implement gfx_free(g) = let
    val+ ~GFX_BOX(r) = g
    val () = pool_free(r.tiles)
    val () = arrayptr_free(r.hold)
    val () = arrayptr_free(r.slot)
    val () = arrayptr_free(r.dirt)
    val () = arrayptr_free(r.undo)
    val () = arrayptr_free(r.ents)
    val () = arrayptr_free(r.line)
    val () = arrayptr_free(r.frame)
in
    arrayptr_free(r.dock)
end

// Bellek gfx_new'da hazirdir.
implement gfx_init(gio | g) = ()

implement gfx_tile_create(gio | t, g) = let
    val+ @GFX_BOX(r) = g
    val ok = pool_claim(r, t)
    prval () = fold@(g)
in
    ok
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
