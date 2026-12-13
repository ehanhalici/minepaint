// src/canvas/stroke_pure.dats
// SAF (M008): vurus penceresi ve Catmull-Rom alt adim hesabi (canvas/stroke_pure.sats). Etki kaniti ve GL yoktur;
// float islem sirasi eski stroke_queue.dats ifadeleriyle aynidir (tests/canvas altin GL izi bayt bayt ayni).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
staload "sys/fmath.sats"
staload "canvas/view_pure.sats"
staload "sys/nzfloat.sats"
staload "canvas/stroke_pure.sats"

fn i2f{i:int | ~F32_EXACT_INT <= i; i <= F32_EXACT_INT}(i: int(i)):<> float = int2float_exact(i)

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

fn origin():<> StrokePoint = @{x = 0.0f, y = 0.0f, pressure = 0.0f, time = 0.0}

implement stroke_window_empty() = @{n = 0, p0 = origin(), p1 = origin(), p2 = origin()}

implement stroke_point(inp, elapsed) =
    @{x = inp.wx, y = inp.wy, pressure = inp.pressure, time = elapsed}

implement stroke_window_start(inp) =
    @{n = 1, p0 = stroke_point(inp, 0.0), p1 = origin(), p2 = origin()}

// --- Kubik enterpolasyon ---
// Catmull-Rom bir eksen: t, t^2, t^3 onceden hesaplanir.
fn catmull(
    t: float,
    t2: float,
    t3: float,
    v0: float,
    v1: float,
    v2: float,
    v3: float
):<> float = let
    val c1 = f_mul(2.0f, v1)
    val c2 = f_mul(f_add(f_sub(0.0f, v0), v2), t)
    val c3 = f_mul(f_add(f_sub(f_mul(2.0f, v0), f_mul(5.0f, v1)), f_sub(f_mul(4.0f, v2), v3)), t2)
    val c4 = f_mul(f_add(f_sub(0.0f, v0), f_sub(f_mul(3.0f, v1), f_sub(f_mul(3.0f, v2), v3))), t3)
in
    f_mul(0.5f, f_add(c1, f_add(c2, f_add(c3, c4))))
end

fn interpolate_cubic(
    t: float,
    p0: StrokePoint,
    p1: StrokePoint,
    p2: StrokePoint,
    p3: StrokePoint
):<> StrokePoint = let
    val t2 = f_mul(t, t)
    val t3 = f_mul(t2, t)
    val res_x = catmull(t, t2, t3, p0.x, p1.x, p2.x, p3.x)
    val res_y = catmull(t, t2, t3, p0.y, p1.y, p2.y, p3.y)
    val res_p = f_add(p1.pressure, f_mul(f_sub(p2.pressure, p1.pressure), t))
    val res_t = p1.time + (p2.time - p1.time) * g0float2float_float_double(t)
in
    @{x = res_x, y = res_y, pressure = res_p, time = res_t}
end

// Aday adim sayisi (10 ms ya da 1 piksel basina bir): float'tan int'e donusum tek sahipte, doyurmali ve tipli
// (sys/nzfloat.sats float_trunc_sat: [0, 101) icinde trunc, 101 ve ustu 101, negatif ve NaN 0; sonuc [0, 101]).
typedef StepCandidate = natLte(101)

fn step_candidate(x: float):<> StepCandidate = float_trunc_sat(x, 101)

fn larger_candidate(a: StepCandidate, b: StepCandidate):<> StepCandidate = if a >= b then a else b

// Alt adim sayisi SPESIFIKASYONU (kalite/maliyet ayari, ret anlami yok): aday [0, 101] tipte; 0 (sifir uzunluk, sifir
// sure ya da NaN) bir adimla, 101 (tavan) 100 adimla cizilir, [1, 100] aynen. Tum aday kumesinin toplam eslemesidir
// (eski `c < 1 -> 1, c > 100 -> 100` kirpmasiyla ayni sonuc; aralik disi aday tipte yoktur).
fn step_count_of(c: StepCandidate):<> StepCount = if c = 0 then 1 else if c = 101 then 100 else c

fn calc_step_count(dt_f: float, p1: StrokePoint, p2: StrokePoint):<> @(StepCount, double) = let
    val dx = f_sub(p2.x, p1.x)
    val dy = f_sub(p2.y, p1.y)
    // powf(d, 2.0f) yerine d * d: clang -O3 powf(x, 2) cagrisini zaten x * x'e cevirirdi (ayni bitler, uygulama ikilisi).
    val dist = fm_sqrtf(f_add(f_mul(dx, dx), f_mul(dy, dy)))
    val steps_t = step_candidate(nzf_div(dt_f, posf_lit(FL_0_01())))
    val steps_d = step_candidate(nzf_div(dist, posf_lit(FL_1())))
    // Adim sayisi zaman ve mesafe adaylarinin buyugudur (adim sayisi spesifikasyonu step_count_of'ta).
    val steps = step_count_of(larger_candidate(steps_t, steps_d))
    val sub_dtime_f = nzf_div(dt_f, posf_of_pos(steps))
in
    @(steps, g0float2float_float_double(sub_dtime_f))
end

// p0, p1, p2, p3 penceresinde p1 -> p2 segmenti: sure en az 0.1 ms (sifir/negatif sure tek kucuk adim olur).
fn segment_of(p0: StrokePoint, p1: StrokePoint, p2: StrokePoint, p3: StrokePoint):<> Segment = let
    val total_dtime_raw = p2.time - p1.time
    val total_dtime =
        if total_dtime_raw <= 0.0001 then
            0.0001
        else
            total_dtime_raw
    val @(steps, sub_dtime) = calc_step_count(g0float2float_double_float(total_dtime), p1, p2)
in
    @{p0 = p0, p1 = p1, p2 = p2, p3 = p3, steps = steps, sub_dtime = sub_dtime}
end

// Hazir olmayan pencerede segment kullanilmaz (bayrak false); yine de tipli, hesapsiz bir deger doner.
fn unused_segment(pt: StrokePoint):<> Segment =
    @{p0 = pt, p1 = pt, p2 = pt, p3 = pt, steps = 1, sub_dtime = 0.0}

fn window3(a: StrokePoint, b: StrokePoint, c: StrokePoint):<> StrokeWindow =
    @{n = 3, p0 = a, p1 = b, p2 = c}

implement stroke_window_push(w, pt) = let
    val n = w.n
in
    if n >= 3 then
        @(true, segment_of(w.p0, w.p1, w.p2, pt), window3(w.p1, w.p2, pt))
    else if n = 2 then
        @(false, unused_segment(pt), window3(w.p0, w.p1, pt))
    else if n = 1 then
        @(false, unused_segment(pt), @{n = 2, p0 = w.p0, p1 = pt, p2 = w.p2})
    else
        @(false, unused_segment(pt), @{n = 1, p0 = pt, p1 = w.p1, p2 = w.p2})
end

// Penceredeki son nokta (bos pencerede p0 = origin).
fn last_point(w: StrokeWindow):<> StrokePoint = let
    val n = w.n
in
    if n >= 3 then
        w.p2
    else if n = 2 then
        w.p1
    else
        w.p0
end

fn same_xy(p: StrokePoint, x: float, y: float):<> bool = g0float_eq(p.x, x) && g0float_eq(p.y, y)

// Pencerede cizilmemis kalan son segment (vurus sonu): son noktanin kopyasi p3 (3 nokta) ya da p0 ve p3 (2 nokta).
fn window_flush(w: StrokeWindow):<> @(bool, Segment) = let
    val n = w.n
in
    if n >= 3 then
        @(true, segment_of(w.p0, w.p1, w.p2, w.p2))
    else if n = 2 then
        @(true, segment_of(w.p0, w.p0, w.p1, w.p1))
    else
        @(false, unused_segment(w.p0))
end

implement stroke_window_finish(w, inp, elapsed) = let
    val last = last_point(w)
    val rel = @{x = inp.wx, y = inp.wy, pressure = last.pressure, time = elapsed}
    val nothing = unused_segment(last)
in
    if w.n = 0 then
        @(false, nothing, false, nothing)
    else if same_xy(last, inp.wx, inp.wy) then let
        val @(f, seg_f) = window_flush(w)
    in
        @(false, nothing, f, seg_f)
    end else let
        val @(r, seg_r, w2) = stroke_window_push(w, rel)
        val @(f, seg_f) = window_flush(w2)
    in
        @(r, seg_r, f, seg_f)
    end
end

// Parametre t = i / steps (steps tipte [1, 100]: bolen posf_of_pos, i2f ile ayni donusum).
fn spline_t{st:pos | st <= 100}{i:nat | i <= st}(i: int(i), steps: int(st)):<> float =
    nzf_div(i2f(i), posf_of_pos(steps))

implement segment_point(seg, steps, i) =
    interpolate_cubic(spline_t(i, steps), seg.p0, seg.p1, seg.p2, seg.p3)

implement stroke_hold_point(w, elapsed) = let
    val last = last_point(w)
in
    @(w.n > 0, @{x = last.x, y = last.y, pressure = last.pressure, time = elapsed})
end

implement stroke_settle_target(w, inp) = let
    val last = last_point(w)
in
    @(w.n > 0, @{x = inp.wx, y = inp.wy, pressure = last.pressure, time = 0.0})
end

implement settle_reached(sx, sy, t) = let
    val dx = f_sub(t.x, sx)
    val dy = f_sub(t.y, sy)
in
    f_add(f_mul(dx, dx), f_mul(dy, dy)) <= 0.25f
end
