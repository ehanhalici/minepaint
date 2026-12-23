// tests/windows/gfx_glue.dats
// modul: gfx
// Uc arka ucun (gl, cpu, dx) ORTAK piksel sahnesi (gfx_scene.c) icin ince sarmalayicilar: yalniz gfx/gfx.sats yuzu surulur,
// arka ucun durumu acilmaz. Cizim kaniti parametredir (C'de yoktur): burada uretilmez.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "sys/mem_io.sats"
staload "sys/screen_px.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "canvas/tile_pure.sats"
staload "canvas/view_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"

fn tile_of(t: int): TileIx = let
    val @(_, k) = ix_try(t, TILE_ARR)
in
    k
end

fn coord(c: int): TileCoord = bounded_clamp(airlock_int(c), ~1000, 1000)

// Dab'in dokundugu tile'a basilir (canvas'in yaptigi gibi). Donus: 1 basildi.
extern fun gs_dab(
    gio: !GFX_IO | g: !Gfx, t: int, tx: int, ty: int, erase: int, x: float, y: float, radius: float, cr: float, cg: float,
    cb: float, opq: float, hardness: float, aspect: float, angle: float
): int = "ext#gs_dab"
implement gs_dab(gio | g, t, tx, ty, erase, x, y, radius, cr, cg, cb, opq, hardness, aspect, angle) = let
    val mode = (if erase = 0 then DrawPaint() else DrawErase()): DrawMode
    val d = @{
        x = x, y = y, radius = @{wpx = radius}, rgb = @{sr = cr, sg = cg, sb = cb}, opaque = opq, hardness = hardness,
        aspect = aspect, angle = @{deg = angle}, extent = DabFinite()
    }: Dab
    val cmd = dab_command(mode, d)
    val ttx = coord(tx)
    val tty = coord(ty)
    val br = dab_blocks(cmd, ttx, tty)
in
    if br.any then let
        val () = gfx_dab(gio | tile_of(t), ttx, tty, cmd, br, g)
    in
        1
    end else
        0
end

// Geri al havuzu tam boya getirilir: atlaslarin hepsi sinanir.
vtypedef Undo = GfxUndo(UNDO_CHUNKS)
extern fun gs_undo_new(mio: !MEM_IO, gio: !GFX_IO | ): Option_vt(Undo) = "ext#gs_undo_new"
extern fun gs_undo_free(u: Option_vt(Undo)): void = "ext#gs_undo_free"
implement gs_undo_new(mio, gio | ) = let
    val u = gfx_undo_new()
    val ok = gfx_undo_fit(mio, gio | u, UNDO_CHUNKS)
in
    if ok then Some_vt(u) else let
        val () = gfx_undo_free(u)
    in
        None_vt()
    end
end
implement gs_undo_free(u) =
    case+ u of
    | ~Some_vt(u) => gfx_undo_free(u)
    | ~None_vt() => ()

extern fun gs_patch(
    gio: !GFX_IO | g: !Gfx, u: !Option_vt(Undo), swap: int, slot: int, t: int, bx: int, by: int
): void = "ext#gs_patch"
implement gs_patch(gio | g, u, swap, slot, t, bx, by) = let
    val @(_, s) = ix_try(slot, PATCH_CAP)
    val @(_, x) = ix_try(bx, BLOCKS_PER_SIDE)
    val @(_, y) = ix_try(by, BLOCKS_PER_SIDE)
    val r = s mod 4096
    val p = @{
        slot = s, tile = tile_of(t), bx = x, by = y, atlas = s / 4096, ax = (r mod 64) * 64, ay = (r / 64) * 64, px = x * 64,
        py = y * 64
    }: PatchIn(UNDO_CHUNKS)
in
    case+ u of
    | @Some_vt(v) => let
            val () = if swap = 0 then gfx_patch_save(gio | p, v, g) else gfx_patch_swap(gio | p, v, g)
            prval () = fold@(u)
        in
        end
    | None_vt() => ()
end

fn view_of(vx: int, w: int, h: int, cx: float, cy: float, zoom: float, r: float, g: float, b: float): CanvasView = let
    val @(_, vx) = screen_extent_try(vx)
    val @(_, w) = screen_extent_try(w)
    val @(_, h) = screen_extent_try(h)
in
    @{vx = vx, w = w, h = h, cam_x = cx, cam_y = cy, zoom = posf_floor(zoom, FL_0_02()), bg_r = r, bg_g = g, bg_b = b}
end

// Tuval gecisi: n tile (tx, ty) = (i mod 3 - 1, i / 3 - 1).
fun tiles_from{n:nat | n <= 9}{i:nat | i <= n} .<n-i>. (gio: !GFX_IO | g: !Gfx, v: CanvasView, i: int(i), n: int(n)): void =
    if i < n then let
        val @(vis, q) = tile_draw_plan(coord(i mod 3 - 1), coord(i / 3 - 1), view_rect(v.cam_x, v.cam_y, v.zoom, v.w, v.h))
        val () = if vis then gfx_tile_draw(gio | tile_of(i), q, v, g)
    in
        tiles_from(gio | g, v, i + 1, n)
    end

extern fun gs_canvas(
    gio: !GFX_IO | g: !Gfx, n: int, vx: int, w: int, h: int, cx: float, cy: float, zoom: float, br: float, bg: float, bb: float
): void = "ext#gs_canvas"
implement gs_canvas(gio | g, n, vx, w, h, cx, cy, zoom, br, bg, bb) = let
    val v = view_of(vx, w, h, cx, cy, zoom, br, bg, bb)
    val () = gfx_canvas_begin(gio | v, g)
    val () = gfx_tiles_begin(gio | BlendPremulOnto(), g)
    val () = tiles_from(gio | g, v, 0, bounded_clamp(airlock_int(n), 0, 9))
    val () = gfx_tiles_end(gio | g)
in
    gfx_canvas_end(gio | g)
end

extern fun gs_ui_begin(gio: !GFX_IO | g: !Gfx, w: int, h: int, scale: float): void = "ext#gs_ui_begin"
implement gs_ui_begin(gio | g, w, h, scale) =
    gfx_ui_begin(gio | @{w = w, h = h, ortho_w = g0int2float_int_double(w), ortho_h = g0int2float_int_double(h), scale = scale}, g)

// tag: draw_cmd.sats CmdTag sirasi; prim: Prim sirasi.
extern fun gs_cmd(
    gio: !GFX_IO | g: !Gfx, tag: int, prim: int, x0: float, y0: float, x1: float, y1: float, cr: float, cg: float, cb: float,
    ca: float
): void = "ext#gs_cmd"
implement gs_cmd(gio | g, tag, prim, x0, y0, x1, y1, cr, cg, cb, ca) = let
    val t = (
        if tag = 0 then CmdState2D() else if tag = 1 then CmdFill() else if tag = 2 then CmdFrame()
        else if tag = 3 then CmdBegin() else if tag = 4 then CmdColor3() else if tag = 5 then CmdColor4()
        else if tag = 6 then CmdVertex() else if tag = 7 then CmdVertexC() else if tag = 8 then CmdEnd()
        else if tag = 9 then CmdTexOn() else CmdVertexT()
    ): CmdTag
    val p = (
        if prim = 0 then PrimQuads() else if prim = 1 then PrimQuadStrip() else if prim = 2 then PrimTriangleFan()
        else if prim = 3 then PrimTriangles() else PrimTriangleStrip()
    ): Prim
in
    gfx_ui_cmd(gio | @{tag = t, prim = p, x0 = x0, y0 = y0, x1 = x1, y1 = y1, r = cr, g = cg, b = cb, a = ca}, g)
end

extern fun gs_dock(gio: !GFX_IO | g: !Gfx, px0: int, px1: int, ph: int, w: int): void = "ext#gs_dock"
implement gs_dock(gio | g, px0, px1, ph, w) =
    gfx_dock_capture(gio | @{px0 = px0, px1 = px1, pw = px1 - px0, ph = ph, win_w = w}, g)
