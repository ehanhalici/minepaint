// tests/windows/gfx_pure_glue.dats
// modul: gfx
// gfx_dx'in saf dosyalarinin Linux surucusu (gfx_pure_main.c) icin ince sarmalayicilar: Windows basligi istemez.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "sys/screen_px.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_dx/rot_pure.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/patch_pure.sats"
staload "gfx_dx/fate_pure.sats"
staload "gfx_dx/mix_pure.sats"

extern fun gp_verts(): Verts = "ext#gp_verts"
extern fun gp_verts_free(v: Verts): void = "ext#gp_verts_free"
implement gp_verts() = verts_new()
implement gp_verts_free(v) = arrayptr_free(v)

extern fun gp_dab(
    vs: !Verts, tx: int, ty: int, x: float, y: float, radius: float, hardness: float, aspect: float, angle: float
): int = "ext#gp_dab"
implement gp_dab(vs, tx, ty, x, y, radius, hardness, aspect, angle) = let
    val d = @{
        x = x, y = y, radius = @{wpx = radius}, rgb = @{sr = 1.0f, sg = 0.5f, sb = 0.25f}, opaque = 0.5f, hardness = hardness,
        aspect = aspect, angle = @{deg = angle}, extent = DabFinite()
    }: Dab
in
    dab_verts(vs, dab_command(DrawPaint(), d), bounded_clamp(airlock_int(tx), ~1000, 1000), bounded_clamp(airlock_int(ty), ~1000, 1000))
end

// Arayuz kalemi: C surucusu komutlari tek tek verir; cizilen parca gp_batch ile bildirilir.
extern fun gp_batch(m: int, tex: int): void = "ext#gp_batch"
fn pen_for(w: int, h: int, scale: float): UiPen =
    tri_begin(@{w = w, h = h, ortho_w = 0.0, ortho_h = 0.0, scale = scale}, dock_map(@{px0 = w - 100, px1 = w, pw = 100, ph = h, win_w = w}, w, h))
// Kalemin yeri C surucusundedir (gp_pen_size bayt).
extern fun gp_pen_size(): size_t = "ext#gp_pen_size"
implement gp_pen_size() = sizeof<UiPen>
extern fun gp_pen_set(p: &UiPen >> _, w: int, h: int, scale: float): void = "ext#gp_pen_set"
implement gp_pen_set(p, w, h, scale) = p := pen_for(w, h, scale)

extern fun gp_cmd(
    p: &UiPen, vs: !Verts, n: int, tag: int, prim: int, x0: float, y0: float, x1: float, y1: float, cr: float, cg: float,
    cb: float, ca: float
): int = "ext#gp_cmd"
implement gp_cmd(p, vs, n, tag, prim, x0, y0, x1, y1, cr, cg, cb, ca) = let
    val t = (
        if tag = 0 then CmdState2D() else if tag = 1 then CmdFill() else if tag = 2 then CmdFrame()
        else if tag = 3 then CmdBegin() else if tag = 4 then CmdColor3() else if tag = 5 then CmdColor4()
        else if tag = 6 then CmdVertex() else if tag = 7 then CmdVertexC() else if tag = 8 then CmdEnd()
        else if tag = 9 then CmdTexOn() else CmdVertexT()
    ): CmdTag
    val q = (
        if prim = 0 then PrimQuads() else if prim = 1 then PrimQuadStrip() else if prim = 2 then PrimTriangleFan()
        else if prim = 3 then PrimTriangles() else PrimTriangleStrip()
    ): Prim
    val c = @{tag = t, prim = q, x0 = x0, y0 = y0, x1 = x1, y1 = y1, r = cr, g = cg, b = cb, a = ca}: DrawCmd
    val k = bounded_clamp(airlock_int(n), 0, BATCH_N - CMD_VERTS)
    val s = tri_cmd(p, vs, k, c)
in
    if s.draw then let
        val () = gp_batch(s.m, if s.tex then 1 else 0)
    in
        0
    end else
        s.m
end

extern fun gp_ring(u: int, n: int, mode: &int >> _): int = "ext#gp_ring"
implement gp_ring(u, n, mode) = let
    val @(m, v) = ring_plan(bounded_clamp(airlock_int(u), 0, RING_N), bounded_clamp(airlock_int(n), 0, RING_N))
    val () = mode := m
in
    v
end

// Donus: 0 kalir, 1 kurulur, 2 fazla buyuk.
extern fun gp_fit(ow: int, oh: int, w: int, h: int, seen: int, lost: int): int = "ext#gp_fit"
implement gp_fit(ow, oh, w, h, seen, lost) = let
    val k = fit_plan(ow, oh, w, h, seen <> 0, @{lost = lost <> 0, told = false, short = false})
in
    case+ k.act of
    | FitKeep() => 0
    | FitMake() => 1
    | FitTooBig() => 2
end

// Siniflama: 0 tamam, 1 gorunmuyor, 2 bellek, 3 aygit gitti, 4 baska.
extern fun gp_hr(r: int): int = "ext#gp_hr"
implement gp_hr(r) =
    case+ hr_kind(r) of
    | HrOk() => 0
    | HrOccluded() => 1
    | HrNoMemory() => 2
    | HrLost() => 3
    | HrFailed() => 4

extern fun gp_cos_sin(deg: float, s: &float? >> _): float = "ext#gp_cos_sin"
implement gp_cos_sin(deg, s) = let
    val @(c, sn) = dx_cos_sin(deg)
    val () = s := sn
in
    c
end
