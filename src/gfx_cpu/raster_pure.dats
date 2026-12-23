// src/gfx_cpu/raster_pure.dats
// SAF: arayuz komutlarinin tarayicisi (raster_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "gfx_cpu/row_pure.hats"
staload "sys/nzfloat.sats"
staload "x11/image_box.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_cpu/raster_pure.sats"

// --- Renk ---
typedef ScreenSrc = @{sr = natLte(CQ_MAX), sg = natLte(CQ_MAX), sb = natLte(CQ_MAX), s = Cover}

fn channel_q(x: float):<> natLte(CQ_MAX) = float_trunc_sat(x * 32640.0f + 0.5f, CQ_MAX)

fn src_of(r: float, g: float, b: float, a: float):<> ScreenSrc = let
    val qr = channel_q(r)
    val qg = channel_q(g)
    val qb = channel_q(b)
    val s = float_trunc_sat(a * 65536.0f + 0.5f, COVER_MAX)
in
    @{sr = qr, sg = qg, sb = qb, s = s}
end

// Duz alfa: c' = (cq s + 128 d (65536 - s) + 2^22) / 2^23 (blend_pure.sats ile ayni denklem, tek kanal).
fn{} over_ch{q:nat | q <= CQ_MAX}{s:nat | s <= COVER_MAX}{d:nat | d <= 255}(q: int(q), s: int(s), d: int(d)):<> natLte(255) = let
    prval qs = mul_make{CQ_MAX,s}()
    prval () = mul_elim(qs)
    prval ps = mul_istot{q,s}()
    prval () = mul_mono(ps, qs)
    prval qk = mul_make{255,COVER_MAX - s}()
    prval () = mul_elim(qk)
    prval pk = mul_istot{d,COVER_MAX - s}()
    prval () = mul_mono(pk, qk)
in
    (mul_bounded(ps | q, s) + mul_bounded(pk | d, COVER_MAX - s) * 128 + 4194304) / 8388608
end

fn{} over_px(d: XPixel, c: ScreenSrc):<> XPixel = let
    val r = over_ch(c.sr, c.s, uchar2int1(d.xr))
    val g = over_ch(c.sg, c.s, uchar2int1(d.xg))
    val b = over_ch(c.sb, c.s, uchar2int1(d.xb))
in
    @{xb = uchar_of_byte(b), xg = uchar_of_byte(g), xr = uchar_of_byte(r), xx = uchar_of_byte(0)}
end

// --- Tek renkli dikdortgen ---
fun flat_row{m:nat | m <= IMAGE_N}{b,n:nat | b + n <= m}{i:nat | i <= n} .<n-i>. (
    fr: !ImagePx(m),
    b: int(b),
    n: int(n),
    i: int(i),
    c: ScreenSrc
):<!wrt> void =
    if i < n then let
        val d = arrayptr_get_at(fr, b + i)
        val () = arrayptr_set_at(fr, b + i, over_px(d, c))
    in
        flat_row(fr, b, n, i + 1, c)
    end else
        ()

fun flat_rows{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}{x0,x1:nat | x0 <= x1; x1 <= w}{y1:nat | y1 <= h}{y:nat | y <= y1} .<y1-y>. (
    fr: !ImagePx(n),
    d: ImageDim(w, h, n),
    x0: int(x0),
    x1: int(x1),
    y: int(y),
    y1: int(y1),
    c: ScreenSrc
):<!wrt> void =
    if y < y1 then let
        val () = flat_row(fr, row_at(d, y) + x0, x1 - x0, 0, c)
    in
        flat_rows(fr, d, x0, x1, y + 1, y1, c)
    end else
        ()

fn flat_rect{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), k: ClipIn(w, h), c: ScreenSrc):<!wrt> void =
    flat_rows(fr, d, k.x0, k.x1, k.y0, k.y1, c)

fn f_min(a: float, b: float):<> float = if a < b then a else b

fn f_max(a: float, b: float):<> float =
    (* clamp: iki koordinatin buyugu; kirpma degil *)
    if a < b then b else a

fn box_clip(p: &UiPen, x0: float, y0: float, x1: float, y1: float):<> Clip =
    clip_meet(
        p.win,
        clip_of(edge_px(f_min(x0, x1)), edge_px(f_max(x0, x1)), edge_px(f_min(y0, y1)), edge_px(f_max(y0, y1)))
    )

fn pen_touch(p: &UiPen, k: Clip):<!wrt> void = p.touched := clip_join(p.touched, k)

// Komut dortgeninin fiziksel dikdortgeni.
fn cmd_clip(p: &UiPen, c: DrawCmd):<> Clip =
    box_clip(p, p.scale * c.x0, p.scale * c.y0, p.scale * c.x1, p.scale * c.y1)

fn pen_fill{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, c: DrawCmd):<!wrt> void = let
    val k = cmd_clip(p, c)
    val () = pen_touch(p, k)
in
    flat_rect(fr, d, clip_in(k, d), src_of(c.r, c.g, c.b, c.a))
end

// Cerceve: dikdortgenin 1 fiziksel piksellik ic halkasi; her piksel bir kez (kose cift karismaz).
fn frame_rows{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), k: ClipIn(w, h), s: ScreenSrc):<!wrt> void = let
    val x0 = k.x0
    val x1 = k.x1
    val y0 = k.y0
    val y1 = k.y1
in
    if (x1 - x0 >= 2) * (y1 - y0 >= 2) then let
        val () = flat_rows(fr, d, x0, x1, y0, y0 + 1, s)
        val () = flat_rows(fr, d, x0, x1, y1 - 1, y1, s)
        val () = flat_rows(fr, d, x0, x0 + 1, y0 + 1, y1 - 1, s)
    in
        flat_rows(fr, d, x1 - 1, x1, y0 + 1, y1 - 1, s)
    end else
        flat_rect(fr, d, k, s)
end

fn pen_frame{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, c: DrawCmd):<!wrt> void = let
    val k = cmd_clip(p, c)
    val () = pen_touch(p, k)
in
    frame_rows(fr, d, clip_in(k, d), src_of(c.r, c.g, c.b, c.a))
end

// --- Ucgen ---
// Konumun 1/256 piksele oturtulmasi (en yakina); ayni float ayni tamsayiyi verir. 65536 pikselden uzak kose sinirda kalir.
fn q8_of(x: float):<> Q8 = let
    val @(_, k) = float_floor_sat(x * 256.0f + 0.5f, Q8_MAX)
in
    k
end

// Merkezi (256 p + 128) q'dan KESIN buyuk olan en kucuk piksel, [0, IMAGE_SIDE]'e kirpilir (frame_pure edge_px'in esi).
fn q8_edge(q: Q8):<> EdgePx =
    if q >= ~128 then
        bounded_min((q + 128) / 256, IMAGE_SIDE)
    else
        0

fn q8_min(a: Q8, b: Q8):<> Q8 = bounded_min(a, b)

fn q8_max(a: Q8, b: Q8):<> Q8 = bounded_max(a, b)

fn i2d(i: int):<> double = g0int2float_int_double(i)

fn vtx_before(a: Vtx, b: Vtx):<> bool = (a.vy < b.vy) + (a.vy = b.vy) * (a.vx <= b.vx)

// Kenar a -> b (a once). Satir merkezi yc'de (256 y + 128) kenarin x'i: ax + (yc - ay) dx / dy; dy > 0.
typedef Edge = @{a = Vtx, dx = double, dy = double}

fn edge_of(a: Vtx, b: Vtx):<> Edge = @{a = a, dx = i2d(b.vx - a.vx), dy = i2d(b.vy - a.vy)}

// Piksel p'nin merkezi kenarin saginda mi: (256 p + 128 - ax) dy > n, n = (yc - ay) dx. Carpanlar 2^26'dan kucuk
// tamsayilardir: iki carpim da double'da kesindir; sinama p'de tekduzedir (tests/proofs/kern_gfx_cpu.c G3).
fn right_of(e: Edge, n: double, p: EdgePx):<> bool = i2d(256 * p + 128 - e.a.vx) * e.dy > n

// [lo, hi] icinde kenarin sagindaki ilk piksel (yoksa hi): sinama p'de tekdedir, ikili arama.
fun edge_col{lo,hi:nat | lo <= hi; hi <= IMAGE_SIDE} .<hi-lo>. (e: Edge, n: double, lo: int(lo), hi: int(hi)):<> [p:nat | lo <= p; p <= hi] int(p) =
    if lo < hi then let
        val mid = (lo + hi) / 2
    in
        if right_of(e, n, mid) then edge_col(e, n, lo, mid) else edge_col(e, n, mid + 1, hi)
    end else
        lo

// Bir renk kanalinin duzlemi: a kosesinden (dx, dy) (1/256 piksel) uzakta c0 + dx gx + dy gy.
typedef Plane = @{c0 = float, gx = float, gy = float}
typedef Shade = @{o = Vtx, r = Plane, g = Plane, b = Plane, a = Plane}

fn plane_at(p: Plane, dx: float, dy: float):<> float = p.c0 + dx * p.gx + dy * p.gy

fn shade_at(s: Shade, x: natLt(IMAGE_SIDE), y: natLt(IMAGE_SIDE)):<> ScreenSrc = let
    val dx = int2float_round(256 * x + 128 - s.o.vx)
    val dy = int2float_round(256 * y + 128 - s.o.vy)
in
    src_of(plane_at(s.r, dx, dy), plane_at(s.g, dx, dy), plane_at(s.b, dx, dy), plane_at(s.a, dx, dy))
end

// b: satir y'nin ilk pikselinin indeksi.
fun tri_row{m:nat | m <= IMAGE_N}{b:nat}{y:nat | y < IMAGE_SIDE}{x1:nat | x1 <= IMAGE_SIDE; b + x1 <= m}{x:nat | x <= x1} .<x1-x>. (
    fr: !ImagePx(m),
    b: int(b),
    y: int(y),
    x: int(x),
    x1: int(x1),
    s: Shade
):<!wrt> void =
    if x < x1 then let
        val d = arrayptr_get_at(fr, b + x)
        val () = arrayptr_set_at(fr, b + x, over_px(d, shade_at(s, x, y)))
    in
        tri_row(fr, b, y, x + 1, x1, s)
    end else
        ()

fn tri_span{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(
    fr: !ImagePx(n),
    d: ImageDim(w, h, n),
    y: natLt(h),
    x0: natLte(w),
    x1: natLte(w),
    s: Shade
):<!wrt> void =
    if x0 <= x1 then tri_row(fr, row_at(d, y), y, x0, x1, s) else ()

// Iki kenar arasindaki satirlar [y, y1); sutunlar ucgenin kirpik kutusunda (k) aranir.
fun tri_rows{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}{y1:nat | y1 <= h}{y:nat | y <= y1} .<y1-y>. (
    fr: !ImagePx(n),
    d: ImageDim(w, h, n),
    k: ClipIn(w, h),
    y: int(y),
    y1: int(y1),
    e: Edge,
    f: Edge,
    s: Shade
):<!wrt> void =
    if y < y1 then let
        val yc = 256 * y + 128
        val p = edge_col(e, i2d(yc - e.a.vy) * e.dx, k.x0, k.x1)
        val q = edge_col(f, i2d(yc - f.a.vy) * f.dx, k.x0, k.x1)
        val () = tri_span(fr, d, y, bounded_min(p, q), bounded_max(p, q), s)
    in
        tri_rows(fr, d, k, y + 1, y1, e, f, s)
    end else
        ()

fn tri_band{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), k: ClipIn(w, h), ya: Q8, yb: Q8, e: Edge, f: Edge, s: Shade):<!wrt> void = let
    val y0 = bounded_max(k.y0, q8_edge(ya))
    val y1 = bounded_min(k.y1, q8_edge(yb))
in
    if y0 <= y1 then tri_rows(fr, d, k, y0, y1, e, f, s) else ()
end

// Kose farklari (1/256 piksel): c - a ve b - a.
typedef Span2 = @{bx = float, by = float, cx = float, cy = float}

fn plane_of{s:nat}(c0: float, c1: float, c2: float, d: Span2, det: NzF(s)):<> Plane = let
    val d1 = c1 - c0
    val d2 = c2 - c0
in
    @{c0 = c0, gx = nzf_div(d1 * d.cy - d2 * d.by, det), gy = nzf_div(d2 * d.bx - d1 * d.cx, det)}
end

fn span_of(a: Vtx, b: Vtx, c: Vtx):<> Span2 =
    @{
        bx = int2float_round(b.vx - a.vx),
        by = int2float_round(b.vy - a.vy),
        cx = int2float_round(c.vx - a.vx),
        cy = int2float_round(c.vy - a.vy)
    }

// Iki kat isaretli alan (1/65536 piksel^2): carpanlar 2^26'dan kucuk tamsayi, double'da KESIN.
fn tri_area(a: Vtx, b: Vtx, c: Vtx):<> double =
    i2d(b.vx - a.vx) * i2d(c.vy - a.vy) - i2d(c.vx - a.vx) * i2d(b.vy - a.vy)

// Koseler sirali: a once, c sonra. Yalniz alani TAM sifir olan ucgen atlanir (piksel boyamaz).
fn tri_sorted{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), k: ClipIn(w, h), a: Vtx, b: Vtx, c: Vtx):<!wrt> void = let
    val e = span_of(a, b, c)
    val @(flat, det) = nzf_eq0_test(double2float_round(tri_area(a, b, c)))
in
    if flat then
        ()
    else let
        val s = @{
            o = a,
            r = plane_of(a.r, b.r, c.r, e, det),
            g = plane_of(a.g, b.g, c.g, e, det),
            b = plane_of(a.b, b.b, c.b, e, det),
            a = plane_of(a.a, b.a, c.a, e, det)
        }: Shade
        val long = edge_of(a, c)
        val () = tri_band(fr, d, k, a.vy, b.vy, edge_of(a, b), long, s)
    in
        tri_band(fr, d, k, b.vy, c.vy, edge_of(b, c), long, s)
    end
end

fn tri_fill{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), k: ClipIn(w, h), a: Vtx, b: Vtx, c: Vtx):<!wrt> void =
    if vtx_before(a, b) then
        if vtx_before(b, c) then
            tri_sorted(fr, d, k, a, b, c)
        else if vtx_before(a, c) then
            tri_sorted(fr, d, k, a, c, b)
        else
            tri_sorted(fr, d, k, c, a, b)
    else if vtx_before(a, c) then
        tri_sorted(fr, d, k, b, a, c)
    else if vtx_before(b, c) then
        tri_sorted(fr, d, k, b, c, a)
    else
        tri_sorted(fr, d, k, c, b, a)

// Ucgenin kutusu: her kenarin her satirdaki sutunu bu araliktadir, kutu aramayi yalniz kisaltir.
fn pen_tri{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, a: Vtx, b: Vtx, c: Vtx):<!wrt> void = let
    val k = clip_meet(
        p.win,
        clip_of(
            q8_edge(q8_min(a.vx, q8_min(b.vx, c.vx))), q8_edge(q8_max(a.vx, q8_max(b.vx, c.vx))),
            q8_edge(q8_min(a.vy, q8_min(b.vy, c.vy))), q8_edge(q8_max(a.vy, q8_max(b.vy, c.vy)))
        )
    )
    val () = pen_touch(p, k)
in
    tri_fill(fr, d, clip_in(k, d), a, b, c)
end

// --- Yorumlayici ---
fn vtx_zero():<> Vtx = @{vx = 0, vy = 0, r = 0.0f, g = 0.0f, b = 0.0f, a = 0.0f}

implement pen_begin(scale, win) =
    @{
        scale = scale,
        win = win,
        prim = PrimQuads(),
        n = 0,
        p0 = vtx_zero(),
        p1 = vtx_zero(),
        p2 = vtx_zero(),
        cr = 0.0f,
        cg = 0.0f,
        cb = 0.0f,
        ca = 0.0f,
        touched = clip_none()
    }

implement pen_none() = pen_begin(1.0f, clip_none())

fn pen_color(p: &UiPen, r: float, g: float, b: float, a: float):<!wrt> void =
    (p.cr := r; p.cg := g; p.cb := b; p.ca := a)

// Ilk uc kose siralanir; donus: v'den onceki kose sayisi.
fn pen_push(p: &UiPen, v: Vtx):<!wrt> void = let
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

// Bagimsiz ucgenler: ucuncu kose ucgeni kapatir.
fn vtx_triangles{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, v: Vtx):<!wrt> void =
    if p.n = 2 then let
        val () = pen_tri(fr, d, p, p.p0, p.p1, v)
    in
        p.n := 0
    end else
        pen_push(p, v)

// Dortgen (0, 1, 2, 3) = ucgenler (0, 1, 2) ve (0, 2, 3).
fn vtx_quads{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, v: Vtx):<!wrt> void =
    if p.n = 3 then let
        val () = pen_tri(fr, d, p, p.p0, p.p1, p.p2)
        val () = pen_tri(fr, d, p, p.p0, p.p2, v)
    in
        p.n := 0
    end else
        pen_push(p, v)

// Yelpaze: ilk kose sabit, son kose kayar.
fn vtx_fan{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, v: Vtx):<!wrt> void =
    if p.n >= 2 then let
        val () = pen_tri(fr, d, p, p.p0, p.p1, v)
    in
        p.p1 := v
    end else
        pen_push(p, v)

// Serit (ucgen ya da dortgen: ayni alan): son iki kose kayar.
fn vtx_strip{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, v: Vtx):<!wrt> void =
    if p.n >= 2 then let
        val () = pen_tri(fr, d, p, p.p0, p.p1, v)
        val () = p.p0 := p.p1
    in
        p.p1 := v
    end else
        pen_push(p, v)

fn pen_vertex{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), p: &UiPen, x: float, y: float):<!wrt> void = let
    val v = @{vx = q8_of(p.scale * x), vy = q8_of(p.scale * y), r = p.cr, g = p.cg, b = p.cb, a = p.ca}: Vtx
in
    case+ p.prim of
    | PrimQuads() => vtx_quads(fr, d, p, v)
    | PrimQuadStrip() => vtx_strip(fr, d, p, v)
    | PrimTriangleFan() => vtx_fan(fr, d, p, v)
    | PrimTriangles() => vtx_triangles(fr, d, p, v)
    | PrimTriangleStrip() => vtx_strip(fr, d, p, v)
end

implement pen_cmd(fr, dock, d, dockr, p, c) =
    case+ c.tag of
    | CmdState2D() => ()
    | CmdFill() => pen_fill(fr, d, p, c)
    | CmdFrame() => pen_frame(fr, d, p, c)
    | CmdBegin() => (p.prim := c.prim; p.n := 0)
    | CmdColor3() => pen_color(p, c.r, c.g, c.b, 1.0f)
    | CmdColor4() => pen_color(p, c.r, c.g, c.b, c.a)
    | CmdVertex() => pen_vertex(fr, d, p, c.x0, c.y0)
    | CmdVertexC() => (pen_color(p, c.r, c.g, c.b, c.a); pen_vertex(fr, d, p, c.x0, c.y0))
    | CmdEnd() => p.n := 0
    | CmdTexOn() => let
            val k = clip_meet(p.win, dockr)
            val () = pen_touch(p, k)
        in
            rect_copy(fr, dock, d, k)
        end
    | CmdVertexT() => ()
