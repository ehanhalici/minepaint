// tests/gfx_cpu/scene_glue.dats
// modul: gfx
// CPU arka ucunun kare muhasebesi, birlestiricisi ve tarayicisinin C surucusu (tests/gfx_cpu/scene_main.c) icin ince
// sarmalayicilar: durum kutusu GERCEK gfx_new'dan gelir, islemler scene_pure yuzunden surulur (kabugun cagirdigi islevler).
// Bellek isteyen kabugu (gfx_tile_reserve, gfx_tile_create, gfx_undo_fit, gfx_resize) surucu `ext#` adiyla cagirir:
// kanitlar C'de yoktur, burada uretilemez.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "draw_engine/brush_view.sats"
staload "win/image_box.sats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "canvas/tile_pure.sats"
staload "canvas/view_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_state.sats"
staload "gfx_cpu/scene_pure.sats"
staload "gfx_cpu/surf_pure.sats"
staload "gfx_cpu/spare_pure.sats"

extern fun scn_new(): Gfx = "ext#scn_new"
extern fun scn_free(g: Gfx): void = "ext#scn_free"
extern fun scn_frame(g: !Gfx): ptr = "ext#scn_frame"
implement scn_new() = gfx_new()
implement scn_free(g) = gfx_free(g)
implement scn_frame(g) = let
    val+ @GFX_BOX(r) = g
    val+ @SURF(_, frame, _) = r.surf
    val p = ptrcast(frame)
    prval () = fold@(r.surf)
    prval () = fold@(g)
in
    p
end

fn tile_of(t: int): TileIx = let
    val @(_, k) = ix_try(t, TILE_ARR)
in
    k
end

fn coord(c: int): TileCoord = bounded_clamp(airlock_int(c), ~1000, 1000)

extern fun scn_dab(
    g: !Gfx, t: int, tx: int, ty: int, erase: int, x: float, y: float, radius: float, cr: float, cg: float, cb: float, opq: float
): void = "ext#scn_dab"
implement scn_dab(g, t, tx, ty, erase, x, y, radius, cr, cg, cb, opq) = let
    val mode = (if erase = 0 then DrawPaint() else DrawErase()): DrawMode
    val d = @{
        x = x, y = y, radius = @{wpx = radius}, rgb = @{sr = cr, sg = cg, sb = cb}, opaque = opq, hardness = 0.5f,
        aspect = 1.0f, angle = @{deg = 0.0f}, extent = DabFinite()
    }: Dab
    val cmd = dab_command(mode, d)
    val ttx = coord(tx)
    val tty = coord(ty)
    val+ @GFX_BOX(r) = g
    val () = pool_dab(r, tile_of(t), ttx, tty, cmd, dab_blocks(cmd, ttx, tty))
    prval () = fold@(g)
in
    ()
end

// Yama ilk parcadadir (havuzda en az bir parca vardir).
vtypedef UndoAny = [j:int | 1 <= j; j <= UNDO_CHUNKS] GfxUndo(j)
extern fun scn_undo_new(): UndoAny = "ext#scn_undo_new"
extern fun scn_undo_free(u: UndoAny): void = "ext#scn_undo_free"
extern fun scn_undo_count(u: !UndoAny): int = "ext#scn_undo_count"
implement scn_undo_new() = gfx_undo_new()
implement scn_undo_free(u) = gfx_undo_free(u)
implement scn_undo_count(u) = tiles_count(u)

extern fun scn_patch{j:pos | j <= UNDO_CHUNKS}(g: !Gfx, u: !GfxUndo(j), swap: int, slot: int, t: int, bx: int, by: int): void = "ext#scn_patch"
implement scn_patch{j}(g, u, swap, slot, t, bx, by) = let
    val @(_, s) = ix_try(slot, CHUNK_PATCHES)
    val @(_, x) = ix_try(bx, BLOCKS_PER_SIDE)
    val @(_, y) = ix_try(by, BLOCKS_PER_SIDE)
    val p = @{slot = s, tile = tile_of(t), bx = x, by = y, atlas = 0, ax = 0, ay = 0, px = x * 64, py = y * 64}: PatchIn(j)
    val+ @GFX_BOX(r) = g
    val () = if swap = 0 then pool_patch_save(r, u, p) else pool_patch_swap(r, u, p)
    prval () = fold@(g)
in
    ()
end

// Kare: tuval gorunumu (vx, w, h; kamera), sonra scn_tile'lar, sonra scn_compose.
extern fun scn_open(g: !Gfx, vx: int, w: int, h: int, cx: float, cy: float, zoom: float, bg: float): void = "ext#scn_open"
fn view_of(vx: int, w: int, h: int, cx: float, cy: float, zoom: float, bg: float): CanvasView = let
    val @(_, vx) = screen_extent_try(vx)
    val @(_, w) = screen_extent_try(w)
    val @(_, h) = screen_extent_try(h)
in
    @{vx = vx, w = w, h = h, cam_x = cx, cam_y = cy, zoom = posf_floor(zoom, FL_0_02()), bg_r = bg, bg_g = bg, bg_b = 0.25f}
end
implement scn_open(g, vx, w, h, cx, cy, zoom, bg) = let
    val+ @GFX_BOX(r) = g
    val () = scene_open(r, view_of(vx, w, h, cx, cy, zoom, bg))
    prval () = fold@(g)
in
    ()
end

extern fun scn_tile(g: !Gfx, t: int, tx: int, ty: int): void = "ext#scn_tile"
implement scn_tile(g, t, tx, ty) = let
    val+ @GFX_BOX(r) = g
    val v = r.sc.view
    val @(vis, q) = tile_draw_plan(coord(tx), coord(ty), view_rect(v.cam_x, v.cam_y, v.zoom, v.w, v.h))
    val () = if vis then scene_tile(r, tile_of(t), q) else ()
    prval () = fold@(g)
in
    ()
end

extern fun scn_compose(g: !Gfx, w: int, h: int, scale: float): void = "ext#scn_compose"
implement scn_compose(g, w, h, scale) = let
    val+ @GFX_BOX(r) = g
    val () = scene_compose(r, @{w = w, h = h, ortho_w = 0.0, ortho_h = 0.0, scale = scale})
    prval () = fold@(g)
in
    ()
end

// tag: 0 Fill, 1 Frame, 2 Begin(prim k), 3 VertexC, 4 End, 5 TexOn
extern fun scn_ui(
    g: !Gfx, tag: int, k: int, x0: float, y0: float, x1: float, y1: float, cr: float, cg: float, cb: float, ca: float
): void = "ext#scn_ui"
implement scn_ui(g, tag, k, x0, y0, x1, y1, cr, cg, cb, ca) = let
    val t = (
        if tag = 0 then CmdFill() else if tag = 1 then CmdFrame() else if tag = 2 then CmdBegin()
        else if tag = 3 then CmdVertexC() else if tag = 4 then CmdEnd() else CmdTexOn()
    ): CmdTag
    val p = (
        if k = 0 then PrimQuads() else if k = 1 then PrimQuadStrip() else if k = 2 then PrimTriangleFan()
        else if k = 3 then PrimTriangles() else PrimTriangleStrip()
    ): Prim
    val+ @GFX_BOX(r) = g
    val () = scene_ui(r, @{tag = t, prim = p, x0 = x0, y0 = y0, x1 = x1, y1 = y1, r = cr, g = cg, b = cb, a = ca})
    prval () = fold@(g)
in
    ()
end

extern fun scn_dock(g: !Gfx, px0: int, px1: int, ph: int, w: int): void = "ext#scn_dock"
implement scn_dock(g, px0, px1, ph, w) = let
    val+ @GFX_BOX(r) = g
    val () = scene_dock_save(r, @{px0 = px0, px1 = px1, pw = 0, ph = ph, win_w = w})
    prval () = fold@(g)
in
    ()
end

extern fun scn_expose(g: !Gfx): void = "ext#scn_expose"
implement scn_expose(g) = let
    val+ @GFX_BOX(r) = g
    val () = scene_expose(r)
    prval () = fold@(g)
in
    ()
end

// Gonderilecek dikdortgenler C'ye verilir (pencerenin modeli orada).
extern fun scnc_send(x0: int, x1: int, y0: int, y1: int): void = "ext#scnc_send"
extern fun scn_send(g: !Gfx, ok: int): void = "ext#scn_send"
implement scn_send(g, ok) = let
    val+ @GFX_BOX(r) = g
    val @(a, b) = scene_send(r.sc)
    val () = scnc_send(a.x0, a.x1, a.y0, a.y1)
    val () = scnc_send(b.x0, b.x1, b.y0, b.y1)
    val () = scene_sent(r, ok <> 0)
    prval () = fold@(g)
in
    ()
end
