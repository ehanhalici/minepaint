// tests/gfx_cpu/cam_glue.dats
// modul: gfx
// Kameranin bellek kapisinin (canvas/canvas.dats cv_settle_camera) C surucusu (tests/gfx_cpu/cam_main.c) icin ince
// sarmalayicilar: saf halka sayimi (tile_pure.sats) ve cizilen karenin kamerasi, kurulan tile ve yedek sayisi.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"
staload "sys/nzfloat.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "gfx/gfx.sats"
staload "gfx_cpu/spare_pure.sats"
staload "gfx_state.sats"

fn coord(c: int): TileCoord = bounded_clamp(airlock_int(c), ~TILE_COORD_MAX, TILE_COORD_MAX)
fn lix(l: int): LIx = let
    val @(_, k) = ix_try(l, LAYER_CAP)
in
    k
end

// Tile (l, tx, ty) tabloya katman.dats create_tile'in yaptigi gibi islenir; n: katmandaki tile sayisi. Doner: kabul.
extern fun camt_put(
    table: !arrayptr(Entry, TABLE_ARR), txs: !arrayptr(TileCoord, TILE_ARR), tys: !arrayptr(TileCoord, TILE_ARR),
    l: int, n: int, tx: int, ty: int
): int = "ext#camt_put"
implement camt_put(table, txs, tys, l, n, tx, ty) = let
    val l = lix(l)
    val @(_, n) = ix_try(n, MAX_TILES + 1)
    val x = coord(tx)
    val y = coord(ty)
    val p = tile_create_plan(table, l, n, x, y)
in
    if p.ok then let
        val () = tile_commit_slot(table, l, p.slot, p.tile)
        val () = arrayptr_set_at(txs, p.tile, x)
        val () = arrayptr_set_at(tys, p.tile, y)
    in
        1
    end else
        0
end

// Doner: ring_missing * 100 + ring_need.
extern fun camt_ring(
    table: !arrayptr(Entry, TABLE_ARR), txs: !arrayptr(TileCoord, TILE_ARR), tys: !arrayptr(TileCoord, TILE_ARR),
    known: int, fl: int, fx: int, fy: int, l: int, tx: int, ty: int
): int = "ext#camt_ring"
implement camt_ring(table, txs, tys, known, fl, fx, fy, l, tx, ty) = let
    val f = @{known = known <> 0, l = lix(fl), fx = coord(fx), fy = coord(fy)}: Focus
in
    100 * ring_missing(table, txs, tys, f) + ring_need(table, txs, tys, f, lix(l), coord(tx), coord(ty))
end

// Son cizilen karenin kamerasi (cv_render): kabul edilmis kamera.
extern fun camt_view(g: !Gfx, x: &float? >> float, y: &float? >> float, z: &float? >> float): void = "ext#camt_view"
implement camt_view(g, x, y, z) = let
    val+ @GFX_BOX(r) = g
    val () = x := r.sc.view.cam_x
    val () = y := r.sc.view.cam_y
    val () = z := nzf_val(r.sc.view.zoom)
    prval () = fold@(g)
in
    ()
end

extern fun camt_spare(g: !Gfx): int = "ext#camt_spare"
implement camt_spare(g) = let
    val+ @GFX_BOX(r) = g
    val n = tiles_count(r.spare)
    prval () = fold@(g)
in
    n
end

// Tile t'nin yeri dolu mu.
extern fun camt_has(g: !Gfx, t: int): int = "ext#camt_has"
implement camt_has(g, t) = let
    val @(_, k) = ix_try(t, TILE_ARR)
    val+ @GFX_BOX(r) = g
    val (at, back | p) = cell_borrow(r.tiles, k)
    val ok = px_here(!p)
    prval () = arrayptr_addback(back(at) | r.tiles)
    prval () = fold@(g)
in
    if ok then 1 else 0
end

// Dolu tile'in piksellerinin adresi (yalniz okunur; bos yerde NULL).
extern fun camt_px(g: !Gfx, t: int): ptr = "ext#camt_px"
implement camt_px(g, t) = let
    val @(_, k) = ix_try(t, TILE_ARR)
    val+ @GFX_BOX(r) = g
    val (at, back | p) = cell_borrow(r.tiles, k)
    val q = ptrcast(!p)
    prval () = arrayptr_addback(back(at) | r.tiles)
    prval () = fold@(g)
in
    q
end
