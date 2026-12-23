// src/gfx_dx/vert_pure.dats
// SAF: komut -> ucgen listesi (vert_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "sys/screen_px.sats"
staload "gfx/draw_cmd.sats"
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "canvas/tile_pure.sats"
staload "gfx_dx/rot_pure.sats"
staload "gfx_dx/vert_pure.sats"

fn vert_zero():<> Vert = @{x = 0.0f, y = 0.0f, u = 0.0f, v = 0.0f, r = 0.0f, g = 0.0f, b = 0.0f, a = 0.0f}

implement verts_new() = arrayptr_make_elt<Vert>(i2sz(BATCH_N), vert_zero())

// --- Izdusum ---
implement proj_tile() = @{ax = 0.001953125f, ay = 0.001953125f}

fn proj_axis(n: int):<> float = let
    val k = airlock_int(n)
in
    if (1 <= k) * (k <= SCREEN_PX_MAX) then nzf_div(2.0f, posf_of_pos(k)) else 0.0f
end

implement proj_of(w, h) = @{ax = proj_axis(w), ay = proj_axis(h)}

implement proj_x(p, x) = p.ax * x - 1.0f

implement proj_y(p, y) = 1.0f - p.ay * y

implement port_tile() = @{x = 0.0f, y = 0.0f, w = 1024.0f, h = 1024.0f}

fn extent_f(n: int):<> float = let
    val @(_, k) = screen_extent_try(n)
in
    int2float_exact(k)
end

implement port_window(w, h) = @{x = 0.0f, y = 0.0f, w = extent_f(w), h = extent_f(h)}

implement port_canvas(v) =
    @{x = int2float_exact(v.vx), y = 0.0f, w = int2float_exact(v.w), h = int2float_exact(v.h)}

// --- Dizi ---
fn put(vs: !Verts, i: natLt(BATCH_N), p: Proj, c: Vert):<!wrt> void =
    arrayptr_set_at(vs, i, @{x = proj_x(p, c.x), y = proj_y(p, c.y), u = c.u, v = c.v, r = c.r, g = c.g, b = c.b, a = c.a})

fn put_tri{n:nat | n + 3 <= BATCH_N}(vs: !Verts, n: int(n), p: Proj, a: Vert, b: Vert, c: Vert):<!wrt> int(n + 3) = let
    val () = put(vs, n, p, a)
    val () = put(vs, n + 1, p, b)
    val () = put(vs, n + 2, p, c)
in
    n + 3
end

// Dortgen (0, 1, 2, 3) = ucgenler (0, 1, 2) ve (0, 2, 3).
fn put_quad{n:nat | n + 6 <= BATCH_N}(vs: !Verts, n: int(n), p: Proj, a: Vert, b: Vert, c: Vert, d: Vert):<!wrt> int(n + 6) = let
    val m = put_tri(vs, n, p, a, b, c)
in
    put_tri(vs, m, p, a, c, d)
end

// --- Dab ---
// Yelpaze kosesi -> tile pikseli: T R S (GL sirasi); dunya y asagi, FBO y yukari.
typedef DabMap = @{cx = float, cy = float, xx = float, xy = float, yx = float, yy = float}

fn dab_map(xf: DabXform, tx: TileCoord, ty: TileCoord):<> DabMap = let
    val c = world_to_fbo(tile_frame(tx, ty), @{wx = xf.x, wy = xf.y})
    val @(cs, sn) = deg_cos_sin(xf.angle_deg)
in
    @{
        cx = c.fx,
        cy = c.fy,
        xx = cs * xf.sx,
        xy = 0.0f - sn * xf.sy,
        yx = 0.0f - sn * xf.sx,
        yy = 0.0f - cs * xf.sy
    }
end

fn dab_at(m: DabMap, vx: float, vy: float, c: PremulRgba):<> Vert =
    @{
        x = m.cx + (m.xx * vx + m.xy * vy),
        y = m.cy + (m.yx * vx + m.yy * vy),
        u = 0.0f,
        v = 0.0f,
        r = c.pr,
        g = c.pg,
        b = c.pb,
        a = c.pa
    }

fn fan_at(m: DabMap, f: DabFan, i: natLte(FAN_SEGMENTS)):<> Vert = let
    val @(vx, vy) = fan_vertex(f.radius, i)
in
    dab_at(m, vx, vy, f.outer)
end

fun fan_loop{n:nat | n + 3 * FAN_SEGMENTS <= BATCH_N}{i:nat | i <= FAN_SEGMENTS} .<FAN_SEGMENTS-i>. (
    vs: !Verts,
    n: int(n),
    i: int(i),
    m: DabMap,
    f: DabFan,
    o: Vert,
    last: Vert
):<!wrt> int(n + 3 * FAN_SEGMENTS) =
    if i < FAN_SEGMENTS then let
        val next = fan_at(m, f, i + 1)
        val k = put_tri(vs, n + 3 * i, proj_tile(), o, last, next)
    in
        fan_loop(vs, n, i + 1, m, f, o, next)
    end else
        n + 3 * FAN_SEGMENTS

fn fan_verts{n:nat | n + 3 * FAN_SEGMENTS <= BATCH_N}(vs: !Verts, n: int(n), m: DabMap, f: DabFan):<!wrt> int(n + 3 * FAN_SEGMENTS) =
    fan_loop(vs, n, 0, m, f, dab_at(m, 0.0f, 0.0f, f.inner), fan_at(m, f, 0))

implement dab_verts(vs, cmd, tx, ty) = let
    val m = dab_map(cmd.xform, tx, ty)
in
    if cmd.hard then fan_verts(vs, fan_verts(vs, 0, m, cmd.hard_fan), m, cmd.soft_fan) else fan_verts(vs, 0, m, cmd.soft_fan)
end

// --- Tile dortgeni ---
fn tile_at(v: CanvasView, wx: float, wy: float, s: float, t: float):<> Vert = let
    val z = nzf_val(v.zoom)
in
    @{x = v.cam_x + z * wx, y = v.cam_y + z * wy, u = s, v = t, r = 1.0f, g = 1.0f, b = 1.0f, a = 1.0f}
end

implement tile_verts(vs, v, q) =
    put_quad(
        vs, 0, proj_of(v.w, v.h),
        tile_at(v, q.x0, q.y0, q.tex0.ts, q.tex0.tt), tile_at(v, q.x1, q.y0, q.tex1.ts, q.tex0.tt),
        tile_at(v, q.x1, q.y1, q.tex1.ts, q.tex1.tt), tile_at(v, q.x0, q.y1, q.tex0.ts, q.tex1.tt)
    )

// --- Arayuz ---
implement dock_map_none() = @{u0 = 0.0f, du = 0.0f, dv = 0.0f}

// Kesir a / n; n pencere boyutudur (> 0), degilse dokuda bir sey yoktur.
fn part(a: int, n: int):<> float = let
    val k = airlock_int(n)
in
    if (1 <= k) * (k <= SCREEN_PX_MAX) then nzf_div(extent_f(a), posf_of_pos(k)) else 0.0f
end

implement dock_map(d, w, h) = @{u0 = part(d.px0, w), du = part(d.pw, w), dv = part(d.ph, h)}

implement pen_begin(v, dock) =
    @{
        scale = v.scale,
        proj = proj_of(v.w, v.h),
        prim = PrimQuads(),
        n = 0,
        p0 = vert_zero(),
        p1 = vert_zero(),
        p2 = vert_zero(),
        cr = 0.0f,
        cg = 0.0f,
        cb = 0.0f,
        ca = 0.0f,
        tex = false,
        dock = dock
    }

implement pen_none() = pen_begin(@{w = 0, h = 0, ortho_w = 0.0, ortho_h = 0.0, scale = 1.0f}, dock_map_none())

// Beraberlikler GL'nin kuraliyla cozulur (belirtim: cizgi uclari -eps kaydirilir; y yukari oldugu icin satirda yon terstir).
// Sonuclar piksel sinirlaridir; NaN -> 0.
#define EDGE_MAX 65536
typedef Edge = [k:int | ~EDGE_MAX <= k; k <= EDGE_MAX] int(k)
fn floor_px(x: float):<> Edge = let
    val @(_, k) = float_floor_sat(x, EDGE_MAX)
in
    k
end

fn ceil_px(x: float):<> Edge = let
    val k = floor_px(0.0f - x)
in
    ~k
end

// Dolgu: merkezi [x0, x1) icinde olan sutunlar, merkezi (y0, y1] icinde olan satirlar.
fn col_edge(x: float):<> Edge = ceil_px(x - 0.5f)

fn row_edge(y: float):<> Edge = floor_px(y + 0.5f)

// Cizgi: 1 piksellik cizginin sag / alt siniri (sutun ceil(x) - 1, satir floor(y)).
fn col_line(x: float):<> Edge = ceil_px(x)

fn row_line(y: float):<> Edge = floor_px(y + 1.0f)

fn flat_at(p: &UiPen, c: DrawCmd, x: Edge, y: Edge):<> Vert =
    @{x = int2float_exact(x), y = int2float_exact(y), u = 0.0f, v = 0.0f, r = c.r, g = c.g, b = c.b, a = c.a}

// Piksel sinirlarina oturan dolu dikdortgen [x0, x1) x [y0, y1).
fn put_rect{n:nat | n + 6 <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), c: DrawCmd, x0: Edge, y0: Edge, x1: Edge, y1: Edge):<!wrt> int(n + 6) =
    put_quad(vs, n, p.proj, flat_at(p, c, x0, y0), flat_at(p, c, x1, y0), flat_at(p, c, x1, y1), flat_at(p, c, x0, y1))

typedef BoxPx = [x0,x1,y0,y1:int |
    ~EDGE_MAX <= x0; x0 <= x1; x1 <= EDGE_MAX; ~EDGE_MAX <= y0; y0 <= y1; y1 <= EDGE_MAX
] @{x0 = int(x0), x1 = int(x1), y0 = int(y0), y1 = int(y1)}

fn box_of(xa: Edge, xb: Edge, ya: Edge, yb: Edge):<> BoxPx = let
    val x0 = bounded_min(xa, xb)
    val x1 = bounded_max(xa, xb)
    val y0 = bounded_min(ya, yb)
    val y1 = bounded_max(ya, yb)
in
    @{x0 = x0, x1 = x1, y0 = y0, y1 = y1}
end

typedef Added(n:int) = [m:int | n <= m; m <= n + CMD_VERTS] int(m)

fn pen_fill{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), c: DrawCmd):<!wrt> Added(n) = let
    val k = box_of(col_edge(p.scale * c.x0), col_edge(p.scale * c.x1), row_edge(p.scale * c.y0), row_edge(p.scale * c.y1))
in
    put_rect(p, vs, n, c, k.x0, k.y0, k.x1, k.y1)
end

// Cerceve (GL_LINE_LOOP, 1 piksel): koselerin piksellerinden gecen halka, her piksel bir kez (kose cift karismaz).
// k: halkanin sag / alt sinirlari, yani sol sutun [x0 - 1, x0) ve sag sutun [x1 - 1, x1); satirlarda da oyle.
fn pen_frame{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), c: DrawCmd):<!wrt> Added(n) = let
    val k = box_of(col_line(p.scale * c.x0), col_line(p.scale * c.x1), row_line(p.scale * c.y0), row_line(p.scale * c.y1))
    val x0 = (if k.x0 > ~EDGE_MAX then k.x0 - 1 else k.x0): Edge
    val y0 = (if k.y0 > ~EDGE_MAX then k.y0 - 1 else k.y0): Edge
    val x1 = k.x1
    val y1 = k.y1
in
    if (x1 - x0 >= 2) * (y1 - y0 >= 2) then let
        val a = put_rect(p, vs, n, c, x0, y0, x1, y0 + 1)
        val b = put_rect(p, vs, a, c, x0, y1 - 1, x1, y1)
        val d = put_rect(p, vs, b, c, x0, y0 + 1, x0 + 1, y1 - 1)
    in
        put_rect(p, vs, d, c, x1 - 1, y0 + 1, x1, y1 - 1)
    end else
        put_rect(p, vs, n, c, x0, y0, x1, y1)
end

fn pen_color(p: &UiPen, r: float, g: float, b: float, a: float):<!wrt> void =
    (p.cr := r; p.cg := g; p.cb := b; p.ca := a)

fn pen_push(p: &UiPen, v: Vert):<!wrt> void = let
    val n = p.n
in
    if n = 0 then
        (p.p0 := v; p.n := 1)
    else if n = 1 then
        (p.p1 := v; p.n := 2)
    else if n = 2 then
        (p.p2 := v; p.n := 3)
    else
        ()
end

// Yeni kose v: ilkelin kapanan ucgenleri dizide biter.
fn pen_triangles{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), v: Vert):<!wrt> Added(n) =
    if p.n = 2 then let
        val () = p.n := 0
    in
        put_tri(vs, n, p.proj, p.p0, p.p1, v)
    end else let
        val () = pen_push(p, v)
    in
        n
    end

fn pen_quads{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), v: Vert):<!wrt> Added(n) =
    if p.n = 3 then let
        val () = p.n := 0
    in
        put_quad(vs, n, p.proj, p.p0, p.p1, p.p2, v)
    end else let
        val () = pen_push(p, v)
    in
        n
    end

// Yelpaze: ilk kose sabit, son kose kayar.
fn pen_fan{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), v: Vert):<!wrt> Added(n) =
    if p.n >= 2 then let
        val m = put_tri(vs, n, p.proj, p.p0, p.p1, v)
        val () = p.p1 := v
    in
        m
    end else let
        val () = pen_push(p, v)
    in
        n
    end

// Dortgen seridi: (p0, p1, v, p2) dortgeni kapanir, son iki kose kayar. Kosegen GL surucusuyle ayni (p0 - v).
fn pen_quad_strip{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), v: Vert):<!wrt> Added(n) =
    if p.n = 3 then let
        val m = put_quad(vs, n, p.proj, p.p0, p.p1, v, p.p2)
        val () = p.p0 := p.p2
        val () = p.p1 := v
        val () = p.n := 2
    in
        m
    end else let
        val () = pen_push(p, v)
    in
        n
    end

// Ucgen seridi: son iki kose kayar.
fn pen_strip{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), v: Vert):<!wrt> Added(n) =
    if p.n >= 2 then let
        val m = put_tri(vs, n, p.proj, p.p0, p.p1, v)
        val () = p.p0 := p.p1
        val () = p.p1 := v
    in
        m
    end else let
        val () = pen_push(p, v)
    in
        n
    end

// Yatay kenar tam satir merkezindeyse GL o satiri kenarin USTUNDEKI ucgene, Direct3D altindakine verir. Boyle kosenin y'si
// kenar izgarasinin bir adimi (1/256 piksel: Direct3D 11'in belirttigi 8 bit) asagi alinir; oteki koseler degismez.
fn tie_down(y: float):<> float = let
    val f = y - 0.5f
in
    if int2float_exact(floor_px(f)) = f then y + 0.00390625f else y
end

fn pen_vertex{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, vs: !Verts, n: int(n), x: float, y: float, u: float, w: float):<!wrt> Added(n) = let
    val v = @{x = p.scale * x, y = tie_down(p.scale * y), u = u, v = w, r = p.cr, g = p.cg, b = p.cb, a = p.ca}: Vert
in
    case+ p.prim of
    | PrimQuads() => pen_quads(p, vs, n, v)
    | PrimQuadStrip() => pen_quad_strip(p, vs, n, v)
    | PrimTriangleFan() => pen_fan(p, vs, n, v)
    | PrimTriangles() => pen_triangles(p, vs, n, v)
    | PrimTriangleStrip() => pen_strip(p, vs, n, v)
end

// Yer azaldiysa cizilir, yoksa birikir.
fn step_keep{n,m:int | n <= m; m <= n + CMD_VERTS}(tex: bool, n: int(n), m: int(m)):<> PenStep(n) =
    if m <= BATCH_N - CMD_VERTS then @{draw = false, tex = tex, m = m} else @{draw = true, tex = tex, m = m}

// Doku kipi degisiyorsa bekleyenler once eski kiple cizilir.
fn pen_tex{n:nat | n + CMD_VERTS <= BATCH_N}(p: &UiPen, n: int(n), on: bool):<!wrt> PenStep(n) = let
    val was = p.tex
    val () = p.n := 0
    val () = p.tex := on
in
    if was then (if on then step_keep(was, n, n) else @{draw = true, tex = was, m = n})
    else (if on then @{draw = true, tex = was, m = n} else step_keep(was, n, n))
end

implement pen_cmd(p, vs, n, c) =
    case+ c.tag of
    | CmdState2D() => pen_tex(p, n, false)
    | CmdFill() => step_keep(p.tex, n, pen_fill(p, vs, n, c))
    | CmdFrame() => step_keep(p.tex, n, pen_frame(p, vs, n, c))
    | CmdBegin() => (p.prim := c.prim; p.n := 0; step_keep(p.tex, n, n))
    | CmdColor3() => (pen_color(p, c.r, c.g, c.b, 1.0f); step_keep(p.tex, n, n))
    | CmdColor4() => (pen_color(p, c.r, c.g, c.b, c.a); step_keep(p.tex, n, n))
    | CmdVertex() => step_keep(p.tex, n, pen_vertex(p, vs, n, c.x0, c.y0, 0.0f, 0.0f))
    | CmdVertexC() => (pen_color(p, c.r, c.g, c.b, c.a); step_keep(p.tex, n, pen_vertex(p, vs, n, c.x0, c.y0, 0.0f, 0.0f)))
    | CmdEnd() => (p.n := 0; step_keep(p.tex, n, n))
    | CmdTexOn() => pen_tex(p, n, true)
    | CmdVertexT() =>
        step_keep(p.tex, n, pen_vertex(p, vs, n, c.x0, c.y0, p.dock.u0 + c.r * p.dock.du, (1.0f - c.g) * p.dock.dv))

implement verts_any(n) = n > 0

fun copy_loop{l:addr}{n,i:nat | i <= n; n <= BATCH_N} .<n-i>. (
    done: array_v(Vert, l, i), rest: array_v(Vert?, l + i * sizeof(Vert), n - i) |
    vs: !Verts, p: ptr(l + i * sizeof(Vert)), i: int(i), n: int(n)
):<!wrt> (array_v(Vert, l, n) | void) =
    if i < n then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = ptr_set<Vert>(at | p, arrayptr_get_at(vs, i))
    in
        copy_loop(array_v_extend(done, at), rest | vs, ptr_succ<Vert>(p), i + 1, n)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

implement verts_copy(pf | vs, p, n) = let
    val (all | ()) = copy_loop(array_v_nil(), pf | vs, p, 0, n)
    prval () = pf := all
in
end

// --- Halka ---
implement ring_plan(u, n) = if u + n <= RING_N then @(MAP_KEEP, u) else @(MAP_FRESH, 0)

implement ring_after(v, n) = v + n
