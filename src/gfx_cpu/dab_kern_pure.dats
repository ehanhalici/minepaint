// src/gfx_cpu/dab_kern_pure.dats
// SAF: dab cekirdegi (sekil ve formul: dab_kern_pure.sats; karisim: blend_pure.sats). Dongu govdesi dalsizdir (kapsama disi
// piksel s = 0 ile kendisine karisir): derleyici satiri vektorlestirir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
#include "gfx_cpu/blend_pure.hats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx_cpu/rot_pure.sats"
staload "gfx_cpu/dab_kern_pure.sats"

// Satir boyunca dab uzayi: i. pikselin merkezi (u0 + i du, v0 + i dv); opq opaklik, hard sert cekirdek siniri.
typedef RowGeo = @{
    u0 = float,
    du = float,
    v0 = float,
    dv = float,
    opq = float,
    hard = float
}

fn sel(b: bool, x: float, y: float):<> float = if b then x else y

fn f_abs(x: float):<> float = sel(x < 0.0f, 0.0f - x, x)

// Ilk sekizde bire katlama: (max(|u|, |v|), min(|u|, |v|)).
fn fold_hi(u: float, v: float):<> float = let
    val au = f_abs(u)
    val av = f_abs(v)
in
    sel(au > av, au, av)
end

fn fold_lo(u: float, v: float):<> float = let
    val au = f_abs(u)
    val av = f_abs(v)
in
    sel(au > av, av, au)
end

// Cokgen olcegi d (dab_kern_pure.sats): tan(pi/16), cos(3pi/16)/cos(pi/16), sin(3pi/16)/cos(pi/16). Yalniz katlanmis
// (hi, lo) ciftine baglidir.
fn poly_dist(u: float, v: float):<> float = let
    val hi = fold_hi(u, v)
    val lo = fold_lo(u, v)
    val d1 = hi + lo * 0.19891237f
    val d2 = hi * 0.8477591f + lo * 0.56645447f
in
    sel(d1 > d2, d1, d2)
end

// Iki yelpazenin ust uste kapsamasi: sert cekirdek a1, sonra yumusak a2 = opq (1 - d): a = a2 + a1 (1 - a2). NaN -> 0.
fn dab_alpha(w: RowGeo, d: float):<> float = let
    val t = 1.0f - d
    val a2 = w.opq * sel(t > 0.0f, t, 0.0f)
    val a1 = sel(d <= w.hard, w.opq, 0.0f)
in
    a2 + a1 * (1.0f - a2)
end

fn cover_of(a: float):<> Cover = float_trunc_sat(a * 65536.0f + 0.5f, COVER_MAX)

fn cover_at(w: RowGeo, i: natLt(TILE_SIDE)):<> Cover = let
    val x = int2float_exact(i)
in
    cover_of(dab_alpha(w, poly_dist(w.u0 + x * w.du, w.v0 + x * w.dv)))
end

fun row_loop{b:nat}{n:nat | n <= TILE_SIDE; b + n <= TILE_N}{i:nat | i <= n} .<n-i>. (
    px: !TilePx1024,
    base: int(b),
    n: int(n),
    i: int(i),
    w: RowGeo,
    c: Src
):<!wrt> void =
    if i < n then let
        val k = base + i
        val p = arrayptr_get_at(px, k)
        val () = arrayptr_set_at(px, k, blend_px(p, c, cover_at(w, i)))
    in
        row_loop(px, base, n, i + 1, w, c)
    end else
        ()

// Tile'dan dab uzayina: (dx, dy) piksel merkezinin dab merkezine farki (FBO: y yukari); u = dx ux + dy uy, v = dx vx + dy vy.
typedef DabMap = @{
    cx = float,
    cy = float,
    ux = float,
    uy = float,
    vx = float,
    vy = float
}

// Satir araligi [y, y1], sutun araligi [x0, x0 + n).
fun rows_loop{x0,n:nat | n <= TILE_SIDE; x0 + n <= TILE_SIDE}{y1:nat | y1 < TILE_SIDE}{y:nat | y <= y1 + 1} .<y1+1-y>. (
    px: !TilePx1024,
    x0: int(x0),
    n: int(n),
    y: int(y),
    y1: int(y1),
    m: DabMap,
    opq: float,
    hard: float,
    c: Src
):<!wrt> void =
    if y <= y1 then let
        val xf = int2float_exact(x0)
        val yf = int2float_exact(y)
        val dx = xf + 0.5f - m.cx
        val dy = yf + 0.5f - m.cy
        val w = @{
            u0 = dx * m.ux + dy * m.uy,
            du = m.ux,
            v0 = dx * m.vx + dy * m.vy,
            dv = m.vx,
            opq = opq,
            hard = hard
        }
        val () = row_loop(px, y * TILE_SIDE + x0, n, 0, w, c)
    in
        rows_loop(px, x0, n, y + 1, y1, m, opq, hard, c)
    end else
        ()

// Eksen araligi: dab'in degebilecegi pikseller (merkez +- yaricap, birer piksel payla), [lo, hi]'ye kirpilir.
fn px_bound{lo,hi:int | lo <= hi}(v: float, lo: int(lo), hi: int(hi)):<> [k:int | lo <= k; k <= hi] int(k) = let
    val @(_, k) = float_floor_sat(v, 1073742848)
in
    (* clamp: blok araligi disindaki pikselleri dab zaten boyamaz *)
    bounded_clamp(k, lo, hi)
end

fn channel_q(x: float):<> natLte(CQ_MAX) = float_trunc_sat(x * 32640.0f + 0.5f, CQ_MAX)

fn src_of(mode: DrawMode, c: StraightRgb):<> Src =
    case+ mode of
    | DrawErase() => @{ca = 0, cr = 0, cg = 0, cb = 0}
    | DrawPaint() => let
            val r = channel_q(c.sr)
            val g = channel_q(c.sg)
            val b = channel_q(c.sb)
        in
            @{ca = CQ_MAX, cr = r, cg = g, cb = b}
        end

// Ters donusum: v_dab = S^-1 R^-1 (w - c) / r. Dunya y asagi, FBO y yukari: dunya farki (dx, -dy).
fn dab_map{s1,s2,s3:int | s1 >= 1; s2 >= 1; s3 >= 1}(
    c: FboPt,
    deg: float,
    sx: NzF(s1),
    sy: NzF(s2),
    r: NzF(s3)
):<> DabMap = let
    val @(cs, sn) = deg_cos_sin(deg)
in
    @{
        cx = c.fx,
        cy = c.fy,
        ux = nzf_div(nzf_div(cs, sx), r),
        uy = nzf_div(nzf_div(0.0f - sn, sx), r),
        vx = nzf_div(nzf_div(0.0f - sn, sy), r),
        vy = nzf_div(nzf_div(0.0f - cs, sy), r)
    }
end

fn dab_rect(px: !TilePx1024, cmd: DabCmd, c: FboPt, m: DabMap, br: BlockRange):<!wrt> void = let
    val r = dab_reach(cmd)
    val bx0 = br.bx0
    val bx1 = br.bx1
    val by0 = br.by0
    val by1 = br.by1
in
    if (bx0 <= bx1) * (by0 <= by1) then let
        val x0 = px_bound(c.fx - r - 1.0f, bx0 * 64, bx1 * 64 + 63)
        val x1 = px_bound(c.fx + r + 1.0f, bx0 * 64, bx1 * 64 + 63)
        val y0 = px_bound(c.fy - r - 1.0f, by0 * 64, by1 * 64 + 63)
        val y1 = px_bound(c.fy + r + 1.0f, by0 * 64, by1 * 64 + 63)
        val hard = if cmd.hard then cmd.shade.hardness else ~1.0f
    in
        if (x0 <= x1) * (y0 <= y1) then
            rows_loop(px, x0, x1 - x0 + 1, y0, y1, m, cmd.shade.opaque, hard, src_of(cmd.mode, cmd.shade.rgb))
        else
            ()
    end else
        ()
end

implement dab_tile(px, tx, ty, cmd, br) =
    if br.any then let
        val xf = cmd.xform
        val c = world_to_fbo(tile_frame(tx, ty), @{wx = xf.x, wy = xf.y})
        val @(ok_r, r) = posf_gt_test(cmd.soft_fan.radius, FL_0())
        val @(ok_x, sx) = posf_gt_test(xf.sx, FL_0())
        val @(ok_y, sy) = posf_gt_test(xf.sy, FL_0())
    in
        // sifir yaricap ya da olcek: alan yok, cizim yok
        if ok_r * ok_x * ok_y then
            dab_rect(px, cmd, c, dab_map(c, xf.angle_deg, sx, sy, r), br)
        else
            ()
    end else
        ()
