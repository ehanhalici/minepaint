// src/canvas/preview_pure.dats
// SAF (M008): ham cizgi onizlemesi halkasi ve geometrisi (canvas/preview_pure.sats). Etki kaniti, GL, log ve saat yoktur;
// tum tamsayi aritmetigi sys/bounded_int.hats ile (tasma tipte kanitli). Diziler preview_new'de BIR kez ayrilir;
// bundan sonra hicbir islem tahsis etmez. Taramalar metrikli ve en cok PREVIEW_CAP adimdir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "sys/libc.sats"
staload "sys/nzfloat.sats"
staload "canvas/surface_target.sats"
staload "canvas/stroke_pure.sats"
staload "canvas/preview_pure.sats"

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

// Dizi yuvasi: (head + i) mod PREVIEW_CAP.
fn slot_of(hd: PvIx, i: natLte(2 * PREVIEW_CAP)):<> PvIx = (hd + i) mod PREVIEW_CAP

// Halkaya bir nokta eklenirken yazilacak yuva ve yeni sayaclar: dolu halkada en eski nokta (head) ezilir, head ilerler ve
// imlec ayni mantiksal noktayi gostermeye devam eder (indeksi 1 azalir, 0'da doyar).
fn push_slot(rg: PvRing):<> @(PvIx, PvRing) = let
    val @{head = hd, count = ct, cur = cu} = rg
in
    if ct < PREVIEW_CAP then let
        val rg2: PvRing = @{head = hd, count = ct + 1, cur = cu}
    in
        @(slot_of(hd, ct), rg2)
    end else let
        val hd2 = (hd + 1) mod PREVIEW_CAP
        (* clamp: imlec 0'da doyar (en eski nokta imlecin kendisiyse imlec yeni en eski noktada kalir) *)
        val cu2 = (if cu <= 0 then 0 else cu - 1): [u:nat | u <= PREVIEW_CAP] int(u)
        val rg2: PvRing = @{head = hd2, count = ct, cur = cu2}
    in
        @(hd, rg2)
    end
end

implement preview_new() =
    PREVIEW(@{
        xs = arrayptr_make_elt<float>(i2sz(PREVIEW_CAP), 0.0f),
        ys = arrayptr_make_elt<float>(i2sz(PREVIEW_CAP), 0.0f),
        ps = arrayptr_make_elt<float>(i2sz(PREVIEW_CAP), 0.0f),
        ts = arrayptr_make_elt<double>(i2sz(PREVIEW_CAP), 0.0),
        ring = @{head = 0, count = 0, cur = 0}
    })

implement preview_free(pv) = let
    val+ ~PREVIEW(r) = pv
    val () = arrayptr_free(r.xs)
    val () = arrayptr_free(r.ys)
    val () = arrayptr_free(r.ps)
in
    arrayptr_free(r.ts)
end

implement preview_reset(pv) = let
    val+ @PREVIEW(r) = pv
    val () = r.ring := @{head = 0, count = 0, cur = 0}
    prval () = fold@(pv)
in
    ()
end

implement preview_push(pv, x, y, p, t) = let
    val+ @PREVIEW(r) = pv
    val @(slot, rg) = push_slot(r.ring)
    val () = arrayptr_set_at(r.xs, slot, x)
    val () = arrayptr_set_at(r.ys, slot, y)
    val () = arrayptr_set_at(r.ps, slot, p)
    val () = arrayptr_set_at(r.ts, slot, t)
    val () = r.ring := rg
    prval () = fold@(pv)
in
    ()
end

implement preview_count(pv) = let
    val+ @PREVIEW(r) = pv
    val @{head = hd, count = ct, cur = cu} = r.ring
    prval () = fold@(pv)
in
    ct
end

implement preview_wanted(mode) =
    case+ mode of
    | DrawPaint() => true
    | DrawErase() => false

// Mantiksal nokta li (0 = en eski): @(x, y, basinc, zaman). li < count disindaki yuva bayat ama bellek guvenlidir.
fn raw_at(pv: !Preview, li: natLte(2 * PREVIEW_CAP)):<> @(float, float, float, double) = let
    val+ @PREVIEW(r) = pv
    val @{head = hd, count = ct, cur = cu} = r.ring
    val s = slot_of(hd, li)
    val res = @(
        arrayptr_get_at(r.xs, s),
        arrayptr_get_at(r.ys, s),
        arrayptr_get_at(r.ps, s),
        arrayptr_get_at(r.ts, s)
    )
    prval () = fold@(pv)
in
    res
end

// --- Kuyruk: monoton imlec ---
fn dist2_to(pv: !Preview, li: natLte(2 * PREVIEW_CAP), sx: float, sy: float):<> float = let
    val @(x, y, _, _) = raw_at(pv, li)
    val dx = f_sub(x, sx)
    val dy = f_sub(y, sy)
in
    f_add(f_mul(dx, dx), f_mul(dy, dy))
end

// Imlec i'den ileri: sonraki nokta (i + 1 < ct) S'ye daha uzak degilse (<=) ilerler (olcu ct - i).
fun advance_from{c:nat | c <= PREVIEW_CAP}{i:nat | i <= c} .<c-i>. (
    pv: !Preview,
    ct: int(c),
    sx: float,
    sy: float,
    i: int(i)
):<> [r:nat | r <= c] int(r) =
    if i + 1 < ct then (
        if g0float_lte(dist2_to(pv, i + 1, sx, sy), dist2_to(pv, i, sx, sy)) then
            advance_from(pv, ct, sx, sy, i + 1)
        else
            i
    ) else
        i

// Halka sayaclari tek okumada: count ve imlec (cur <= count tipte).
fn ring_state(pv: !Preview):<> [c,u:int | 0 <= u; u <= c; c <= PREVIEW_CAP] @(int(c), int(u)) = let
    val+ @PREVIEW(r) = pv
    val @{head = hd, count = ct, cur = cu} = r.ring
    prval () = fold@(pv)
in
    @(ct, cu)
end

fn set_cursor(pv: !Preview, u: natLte(PREVIEW_CAP)):<!wrt> void = let
    val+ @PREVIEW(r) = pv
    val @{head = hd, count = ct, cur = cu} = r.ring
    val () = (
        if u <= ct then let
            val rg: PvRing = @{head = hd, count = ct, cur = u}
        in
            r.ring := rg
        end
    )
    prval () = fold@(pv)
in
end

implement preview_advance(pv, sx, sy) = let
    val @(ct, cu) = ring_state(pv)
    val u = advance_from(pv, ct, sx, sy, cu)
in
    set_cursor(pv, u)
end

fn empty_path(sx: float, sy: float):<> PvPath = @{sx = sx, sy = sy, start = 0, n = 0}

implement preview_path(pv, sx, sy) = let
    val @(ct, cu) = ring_state(pv)
in
    if ct <= 0 then
        empty_path(sx, sy)
    else if cu + 1 <= ct then
        @{sx = sx, sy = sy, start = cu + 1, n = ct - (cu + 1)}
    else
        empty_path(sx, sy)
end

implement preview_point(pv, path, j) = let
    val @{sx = sx, sy = sy, start = st, n = pn} = path
in
    if j <= 0 then
        @(sx, sy)
    else let
        val @(x, y, _, _) = raw_at(pv, st + (j - 1))
    in
        @(x, y)
    end
end

implement preview_tail_len(path) = let
    val @{sx = _, sy = _, start = _, n = pn} = path
in
    pn
end

implement preview_has_tail(path) = preview_tail_len(path) > 0

// --- Geometri ---
fn degenerate_quad(x: float, y: float):<> PvQuad =
    @{x0 = x, y0 = y, x1 = x, y1 = y, x2 = x, y2 = y, x3 = x, y3 = y}

// a -> b segmentinin dikdortgeni; n = (-dy, dx) / uzunluk * r. Uzunluk <= 1e-6 (ya da NaN) ise dejenere.
fn quad_of(ax: float, ay: float, bx: float, by: float, r: float):<> PvQuad = let
    val dx = f_sub(bx, ax)
    val dy = f_sub(by, ay)
    val @(ok, len) = posf_gt_test(hypotf(dx, dy), FL_1e_6())
in
    if ok then let
        val nx = f_mul(nzf_div(f_sub(0.0f, dy), len), r)
        val ny = f_mul(nzf_div(dx, len), r)
    in
        @{
            x0 = f_add(ax, nx),
            y0 = f_add(ay, ny),
            x1 = f_add(bx, nx),
            y1 = f_add(by, ny),
            x2 = f_sub(bx, nx),
            y2 = f_sub(by, ny),
            x3 = f_sub(ax, nx),
            y3 = f_sub(ay, ny)
        }
    end else
        degenerate_quad(ax, ay)
end

implement preview_quad(pv, path, j, r) = let
    val @(ax, ay) = preview_point(pv, path, j)
    val @(bx, by) = preview_point(pv, path, j + 1)
in
    quad_of(ax, ay, bx, by, r)
end

// Birim cember uzerindeki k. kose (k * 30 derece): yigin tablosu (tahsis yok), her cagrida kurulur.
typedef CircleVertex = @{
    c = float,
    s = float
}

fn circle_vertex(k: natLt(PREVIEW_FAN)):<> @(float, float) = let
    var tab = @[CircleVertex][12] (
        @{c = 1.0f, s = 0.0f},
        @{c = 0.8660254f, s = 0.5f},
        @{c = 0.5f, s = 0.8660254f},
        @{c = 0.0f, s = 1.0f},
        @{c = ~0.5f, s = 0.8660254f},
        @{c = ~0.8660254f, s = 0.5f},
        @{c = ~1.0f, s = 0.0f},
        @{c = ~0.8660254f, s = ~0.5f},
        @{c = ~0.5f, s = ~0.8660254f},
        @{c = 0.0f, s = ~1.0f},
        @{c = 0.5f, s = ~0.8660254f},
        @{c = 0.8660254f, s = ~0.5f}
    )
    val e = tab[k]
in
    @(e.c, e.s)
end

implement preview_fan_vertex(cx, cy, r, v) =
    if v <= 0 then
        @(cx, cy)
    else let
        val @(c, s) = circle_vertex((v - 1) mod PREVIEW_FAN)
    in
        @(f_add(cx, f_mul(c, r)), f_add(cy, f_mul(s, r)))
    end

// Motorun clamp_radius'u: clamp(exp(taban log-yaricap), 0.2, 1000) (draw_engine/brush.dats restart_stroke).
implement preview_radius(base_radius_log) =
    nzf_val(posf_clamp(expf(base_radius_log), FL_0_2(), FL_1000()))

implement preview_alpha(base_opaque) = nzf_val(unitf_clamp(base_opaque))

// --- Birakmada yetisme ---
// Mesafe karesi bu degerden kucukse iki konum ayni sayilir (0.1 dunya pikseli; float cozunurlugu buyuk koordinatlarda da altinda).
fn near_enough(ax: float, ay: float, bx: float, by: float):<> bool = let
    val dx = f_sub(ax, bx)
    val dy = f_sub(ay, by)
in
    g0float_lte(f_add(f_mul(dx, dx), f_mul(dy, dy)), 0.01f)
end

// Birakma noktasi son ham noktadan farkli mi (bos halkada farkli sayilir).
fn release_differs(pv: !Preview, rx: float, ry: float):<> bool = let
    val ct = preview_count(pv)
in
    if ct <= 0 then
        true
    else let
        val @(x, y, _, _) = raw_at(pv, ct - 1)
    in
        not(near_enough(x, y, rx, ry))
    end
end

implement preview_catch_plan(pv, sx, sy, rx, ry) =
    if near_enough(sx, sy, rx, ry) then
        @{path = empty_path(sx, sy), release = false}
    else let
        val path = preview_path(pv, sx, sy)
        val @{sx = _, sy = _, start = _, n = pn} = path
    in
        @{path = path, release = (pn <= 0) || release_differs(pv, rx, ry)}
    end

// Motora verilen sure: en az 0.0001 s (stroke_pure.dats segment_of ile ayni alt sinir).
fn dtime_of(t: double, t_prev: double):<> double = let
    val d = t - t_prev
in
    (* clamp: sifir/negatif zaman farki motorda tek kucuk adim olur (segment_of ile ayni alt sinir) *)
    if d <= 0.0001 then 0.0001 else d
end

implement preview_catch_point(pv, path, j) = let
    val @{sx = _, sy = _, start = st, n = _} = path
    val @(x, y, p, t) = raw_at(pv, st + j)
    val dt = (
        if st + j <= 0 then
            0.0001
        else let
            val @(_, _, _, t0) = raw_at(pv, (st + j) - 1)
        in
            dtime_of(t, t0)
        end
    ): double
in
    @(@{x = x, y = y, pressure = p, time = t}, dt)
end

implement preview_release_point(pv, rx, ry, t_release) = let
    val ct = preview_count(pv)
in
    if ct <= 0 then
        @(@{x = rx, y = ry, pressure = 0.8f, time = t_release}, 0.0001)
    else let
        val @(_, _, p, t0) = raw_at(pv, ct - 1)
    in
        @(@{x = rx, y = ry, pressure = p, time = t_release}, dtime_of(t_release, t0))
    end
end
