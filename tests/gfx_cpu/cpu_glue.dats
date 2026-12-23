// tests/gfx_cpu/cpu_glue.dats
// modul: gfx
// CPU arka ucunun saf cekirdeklerinin C surucusu (tests/gfx_cpu/cpu_main.c) icin ince sarmalayicilari: duz sayilar alir,
// tipli degerlere BIR kez ayristirir ve GERCEK yolu surer (dab_command -> dab_blocks -> dab_tile). Referans C'dedir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/units.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/mem.sats"
staload "gfx_cpu/rot_pure.sats"
staload "gfx_cpu/dab_kern_pure.sats"
staload "gfx_cpu/patch_kern_pure.sats"

extern fun gcpu_blocks(any: int, bx0: int, bx1: int, by0: int, by1: int): void = "ext#gcpu_blocks"
extern fun gcpu_tile_new(): TilePx1024 = "ext#gcpu_tile_new"
extern fun gcpu_tile_free(px: TilePx1024): void = "ext#gcpu_tile_free"
extern fun gcpu_undo_new(): arrayptr(TilePixel, UNDO_N) = "ext#gcpu_undo_new"
extern fun gcpu_undo_free(u: arrayptr(TilePixel, UNDO_N)): void = "ext#gcpu_undo_free"

implement gcpu_tile_new() = tile_px_calloc(i2sz(TILE_N), sizeof<TilePixel>)
implement gcpu_tile_free(px) = arrayptr_free(px)
implement gcpu_undo_new() = tile_px_calloc(i2sz(UNDO_N), sizeof<TilePixel>)
implement gcpu_undo_free(u) = arrayptr_free(u)

// erase: 0 boya, 1 silgi. draw = 0 ise yalniz bloklar raporlanir (gcpu_blocks), cizilmez.
extern fun gcpu_dab(
    px: !TilePx1024, tx: int, ty: int, erase: int, draw: int,
    x: float, y: float, radius: float, r: float, g: float, b: float,
    opq: float, hardness: float, aspect: float, angle: float
): void = "ext#gcpu_dab"

implement gcpu_dab(px, tx, ty, erase, draw, x, y, radius, r, g, b, opq, hardness, aspect, angle) = let
    val @(_, ttx) = ix_try(tx, 1000)
    val @(_, tty) = ix_try(ty, 1000)
    val mode = (if erase = 0 then DrawPaint() else DrawErase()): DrawMode
    val d = @{
        x = x,
        y = y,
        radius = @{wpx = radius},
        rgb = @{sr = r, sg = g, sb = b},
        opaque = opq,
        hardness = hardness,
        aspect = aspect,
        angle = @{deg = angle},
        extent = DabFinite()
    }: Dab
    val cmd = dab_command(mode, d)
    val br = dab_blocks(cmd, ttx, tty)
    val () = gcpu_blocks(if br.any then 1 else 0, br.bx0, br.bx1, br.by0, br.by1)
in
    if draw <> 0 then dab_tile(px, ttx, tty, cmd, br) else ()
end

fn patch_of(slot: int, bx: int, by: int): PatchInfo = let
    val @(_, s) = ix_try(slot, PATCH_CAP)
    val @(_, x) = ix_try(bx, BLOCKS_PER_SIDE)
    val @(_, y) = ix_try(by, BLOCKS_PER_SIDE)
in
    @{slot = s, tile = 0, bx = x, by = y, atlas = 0, ax = 0, ay = 0, px = x * 64, py = y * 64}
end

extern fun gcpu_save(px: !TilePx1024, u: !arrayptr(TilePixel, UNDO_N), slot: int, bx: int, by: int): void = "ext#gcpu_save"
extern fun gcpu_swap(px: !TilePx1024, u: !arrayptr(TilePixel, UNDO_N), slot: int, bx: int, by: int): void = "ext#gcpu_swap"

implement gcpu_save(px, u, slot, bx, by) = patch_save(px, u, patch_of(slot, bx, by))
implement gcpu_swap(px, u, slot, bx, by) = patch_swap(px, u, patch_of(slot, bx, by))

extern fun gcpu_cos_sin(deg: float, c: &float? >> float, s: &float? >> float): void = "ext#gcpu_cos_sin"

implement gcpu_cos_sin(deg, c, s) = let
    val @(cc, ss) = deg_cos_sin(deg)
    val () = c := cc
in
    s := ss
end
