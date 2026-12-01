// src/canvas/stroke_queue.dats
// The spline window is an integer handle into a node arena.
// main.dats initialises this file at startup.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "gl/gl_io.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/surface_target.sats"
staload "canvas/layer_box.sats"
staload "sys/libc.sats"
staload "canvas/stroke_queue.sats"
#include "canvas/brush_borrow.hats"

fn i2f(i: int): float = g0int2float_int_float(i)

fn f_add(a: float, b: float): float = g0float_add_float(a, b)

fn f_sub(a: float, b: float): float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float): float = g0float_mul_float(a, b)

fn f_div(a: float, b: float): float = g0float_div_float(a, b)

#define STROKE_NONE (~1)

typedef input_point = @{
    x = float,
    y = float,
    pressure = float,
    time = double
}

// Dugum indeksi: arena araliginda kanitli (STROKE_CAP stroke_queue.sats'ta). Ic erisimciler yalniz NIx alir;
// "gecersiz numarada okuma 0 / yazma etkisiz" dali yoktur. Ham kuyruk tutamaci (canvas kaydindaki int) yalniz
// giriste queue_of ile BIR kez StrokeQ'ya (NIx ya da ~1 = bos kuyruk) ayristirilir.
typedef NIx = Ix(STROKE_CAP)

// E.3: arenalar `arrayref(a, STROKE_CAP)`.
val g_alive = arrayref_make_elt<int>(i2sz(STROKE_CAP), 0)
val g_x = arrayref_make_elt<float>(i2sz(STROKE_CAP), 0.0f)
val g_y = arrayref_make_elt<float>(i2sz(STROKE_CAP), 0.0f)
val g_p = arrayref_make_elt<float>(i2sz(STROKE_CAP), 0.0f)
val g_t = arrayref_make_elt<double>(i2sz(STROKE_CAP), 0.0)
val g_next = arrayref_make_elt<StrokeQ>(i2sz(STROKE_CAP), STROKE_NONE)
// Bas dugumde: kendisinden kuyruk sonuna dugum sayisi (bagli liste gezintilerinin olcusu).
val g_len = arrayref_make_elt<Nat>(i2sz(STROKE_CAP), 0)
val g_fresh = ref<int>(0)
val g_nfree = ref<int>(0)
val g_free = arrayref_make_elt<NIx>(i2sz(STROKE_CAP), 0)

// Disaridan (canvas kaydi) gelen ham tutamac BIR kez StrokeQ'ya ayristirilir. Negatif deger "bos kuyruk"tur
// (canvas ~1 saklar). Negatif olmayan deger bu modulun dondurdugu yasayan bir bas dugum olmalidir: aralik disi
// ya da birakilmis dugum canvas sozlesmesinin ihlalidir (kullanim-sonrasi-birakma) ve belirleyici durur;
// eskiden sessizce bos kuyruk (aralik disi) ya da birakilmis zincir (olu dugum) olarak isleniyordu.
fn queue_of(h: int): StrokeQ = let
    val k = airlock_int(h)
in
    if k < 0 then
        STROKE_NONE
    else let
        val @(ok, i) = ix_try(k, STROKE_CAP)
    in
        if ok * (g_alive[i] != 0) then i else anth_die_flat<StrokeQ>(DieContractViolation())
    end
end

fn point_of(e: NIx): input_point = @{x = g_x[e], y = g_y[e], pressure = g_p[e], time = g_t[e]}

fn store_point(e: NIx, pt: input_point): void = let
    val () = g_x[e] := pt.x
    val () = g_y[e] := pt.y
    val () = g_p[e] := pt.pressure
in
    g_t[e] := pt.time
end

// Bos kuyrugun ardili yine bos kuyruktur (~1 tipli "yok"tur, varsayilan deger degil).
fn next_of(q: StrokeQ): StrokeQ = if q >= 0 then g_next[q] else STROKE_NONE

// Sonuc @(bulundu_mu, dugum): bos yuva yoksa @(false, 0); karari cagiran (make_node) verir.
fn alloc_recycled_node(): @(bool, NIx) = let
    val n = !g_nfree - 1
    val () = !g_nfree := n
    val @(ok, i) = ix_try(n, STROKE_CAP)
in
    if ok then @(true, g_free[i]) else @(false, 0)
end

fn alloc_fresh_node(): @(bool, NIx) = let
    val n = !g_fresh
    val @(ok, i) = ix_try(n, STROKE_CAP)
in
    if ok then (!g_fresh := n + 1; @(true, i)) else @(false, 0)
end

fn alloc_node(): @(bool, NIx) =
    if !g_nfree > 0 then alloc_recycled_node() else alloc_fresh_node()

// Yalniz yasayan dugum birakilir ve her dugum yiginda en cok bir kez bulunur: yigin (g_nfree) STROKE_CAP'i
// asamaz. Asarsa (cift birakma) tasarim ihlalidir; eskiden dugum sessizce sizdiriliyordu.
fn recycle_node(e: NIx): void = let
    val n = !g_nfree
    val @(ok, top) = ix_try(n, STROKE_CAP)
    val () = g_alive[e] := 0
    val () = g_next[e] := STROKE_NONE
    val () = g_len[e] := 0
in
    if ok then (g_free[top] := e; !g_nfree := n + 1) else anth_die_void(DieContractViolation())
end

// Dugum havuzu tukenmesi tasarim ihlalidir: her adimda kuyruk en fazla 3 dugume islenir ve cizgi sonunda
// tamamen birakilir, yani STROKE_CAP'e ancak bir sizinti ile ulasilir.
fn make_node(pt: input_point, nxt: StrokeQ): NIx = let
    val @(ok, h0) = alloc_node()
    val h = (if ok then h0 else anth_die_flat<NIx>(DieAllocFailed())): NIx
    val () = store_point(h, pt)
    val () = g_next[h] := nxt
    val () = g_len[h] := 1
    val () = g_alive[h] := 1
in
    h
end

// --- Pür ATS2 ile Kübik Enterpolasyon ---
// Catmull-Rom bir eksen: t, t^2, t^3 onceden hesaplanir.
fn catmull(t: float, t2: float, t3: float, v0: float, v1: float, v2: float, v3: float): float = let
    val c1 = f_mul(2.0f, v1)
    val c2 = f_mul(f_add(f_sub(0.0f, v0), v2), t)
    val c3 = f_mul(f_add(f_sub(f_mul(2.0f, v0), f_mul(5.0f, v1)), f_sub(f_mul(4.0f, v2), v3)), t2)
    val c4 = f_mul(f_add(f_sub(0.0f, v0), f_sub(f_mul(3.0f, v1), f_sub(f_mul(3.0f, v2), v3))), t3)
in
    f_mul(0.5f, f_add(c1, f_add(c2, f_add(c3, c4))))
end

fun interpolate_cubic(
    t: float,
    p0: input_point,
    p1: input_point,
    p2: input_point,
    p3: input_point
): input_point = let
    val t2 = f_mul(t, t)
    val t3 = f_mul(t2, t)
    val res_x = catmull(t, t2, t3, p0.x, p1.x, p2.x, p3.x)
    val res_y = catmull(t, t2, t3, p0.y, p1.y, p2.y, p3.y)
    val res_p = f_add(p1.pressure, f_mul(f_sub(p2.pressure, p1.pressure), t))
    val res_t = p1.time + (p2.time - p1.time) * g0float2float_float_double(t)
in
    @{x = res_x, y = res_y, pressure = res_p, time = res_t}
end

// Olcu n: bas dugumdeki uzunluk sayaci (g_len), her adim bir dugum birakilir; zincir sonunda (~1) durur.
fun free_nodes{n:nat} .<n>. (n: int(n), h: StrokeQ): void =
    if (n > 0) * (h >= 0) then let
        val nxt = g_next[h]
        val () = recycle_node(h)
    in
        free_nodes(n - 1, nxt)
    end else
        ()

// Bos kuyrukta (h = ~1) birakilacak dugum yoktur.
fn free_queue_from(h: StrokeQ): void = if h >= 0 then free_nodes(g_len[h], h)

// n - 1 adim ilerleyerek kuyrugun son dugumune varir (n = bas dugumun uzunluk sayaci; olcu n). Zincir daha
// once biterse (~1) son gercek dugumde durur: sonuc her zaman yasayan bir dugumdur.
fun walk_to_tail{n:nat} .<n>. (n: int(n), h: NIx): NIx =
    if n > 1 then let
        val nx = g_next[h]
    in
        if nx >= 0 then walk_to_tail(n - 1, nx) else h
    end else
        h

fn append_node(h: NIx, pt: input_point): StrokeQ = let
    val len = g_len[h]
    val tail = walk_to_tail(len, h)
    val () = g_next[tail] := make_node(pt, STROKE_NONE)
    val () = g_len[h] := len + 1
in
    h
end

// Bos kuyruk (~1) yeni bas dugumle baslar; dolu kuyrukta nokta sona eklenir.
fn push_queue(h: StrokeQ, pt: input_point): StrokeQ =
    if h >= 0 then append_node(h, pt) else make_node(pt, STROKE_NONE)

// --- Motora Çizim Gönderme ---
// Katmani olmayan hedefte (layer = ~1) motor cagrilmaz.
fn send_stroke_to_engine(
    gio: !GL_IO | tgt: MpTarget,
    brush: int,
    zoom: float,
    x: float,
    y: float,
    pressure: float,
    dtime: double
): void =
    if tgt.layer >= 0 then
        br_stroke_to(gio | brush, tgt, x, y, pressure, 0.0f, 0.0f, dtime, zoom, 0.0f, 0.0f, 0)
    else
        ()

// Segment basina alt adim sayisi: [1, 100] (zamana ve mesafeye gore; tavan cizim maliyeti siniridir).
typedef StepCount = [st:int | 1 <= st; st <= 100] int(st)

// Aday adim sayisi (10 ms ya da 1 piksel basina bir) float'tan int'e yalniz [0, 101) araliginda cevrilir:
// NaN / sonsuz / int disi float C'de float->int icin tanimsizdir. 101 ve ustu tavana, negatif ve NaN tabana
// gidecegi icin doyurma clamp_steps'in sonucunu degistirmez (tanimli girdilerde eski donusumle ayni sayi).
fn step_candidate(x: float): int =
    // donusum yalniz [0, 101) icinde (tanimli); 101 = tavan adayi (-> 100), 0 = taban adayi (-> 1), NaN dahil
    if x >= 0.0f then (if x < 101.0f then g0float2int_float_int(x) else 101) else 0

fn clamp_steps(candidate: int): StepCount = let
    val c = airlock_int(candidate)
in
    (* clamp: alt adim sayisi kalite/maliyet ayaridir, ret anlami yoktur: sifir uzunluklu segment de bir adimla cizilir, uzun/yavas segment 100 adimla (cizim maliyeti tavani) *)
    if c < 1 then 1 else if c > 100 then 100 else c
end

fn calc_step_count(dt_f: float, p1: input_point, p2: input_point): @(StepCount, double) = let
    val dx = f_sub(p2.x, p1.x)
    val dy = f_sub(p2.y, p1.y)
    val dist = sqrtf(f_add(powf(dx, 2.0f), powf(dy, 2.0f)))
    val steps_t = step_candidate(f_div(dt_f, 0.01f))
    val steps_d = step_candidate(f_div(dist, 1.0f))
    // Adim sayisi zaman ve mesafe adaylarinin buyugudur (kirpma clamp_steps'te).
    val steps = clamp_steps(max(steps_t, steps_d))
    val sub_dtime_f = f_div(dt_f, i2f(steps))
in
    @(steps, g0float2float_float_double(sub_dtime_f))
end

fun emit_spline_steps{st:pos}{i:nat | i <= st + 1} .<st+1-i>. (
    gio: !GL_IO | tgt: MpTarget,
    brush: int,
    zoom: float,
    p0: input_point,
    p1: input_point,
    p2: input_point,
    p3: input_point,
    steps: int(st),
    sub_dtime: double,
    i: int(i)
): void =
    if i <= steps then let
        val t = f_div(i2f(i), i2f(steps))
        val p = interpolate_cubic(t, p0, p1, p2, p3)
        val () = send_stroke_to_engine(gio | tgt, brush, zoom, p.x, p.y, p.pressure, sub_dtime)
    in
        emit_spline_steps(gio | tgt, brush, zoom, p0, p1, p2, p3, steps, sub_dtime, i + 1)
    end else
        ()

// --- Spline Kuyruğunu İşleme ---
// Spline: h, p1, p2, p3 penceresinde p1 -> p2 segmentinin alt adimlarini motora gonderir (kuyruga dokunmaz).
fn draw_segment(
    gio: !GL_IO | tgt: MpTarget,
    brush: int,
    zoom: float,
    h: NIx,
    p1: NIx,
    p2: NIx,
    p3: NIx
): void = let
    val p1v = point_of(p1)
    val p2v = point_of(p2)
    val total_dtime_raw = p2v.time - p1v.time
    val total_dtime =
        if total_dtime_raw <= 0.0001 then
            0.0001
        else
            total_dtime_raw
    val @(steps, sub_dtime) = calc_step_count(g0float2float_double_float(total_dtime), p1v, p2v)
in
    emit_spline_steps(gio | tgt, brush, zoom, point_of(h), p1v, p2v, point_of(p3), steps, sub_dtime, 1)
end

// Kuyruk: bas dugumu birakir, p1 yeni bas olur (uzunluk n -> n - 1).
fn advance_head{n:pos}(h: NIx, p1: NIx, n: int(n)): void = let
    val () = g_len[p1] := n - 1
in
    recycle_node(h)
end

// Dort dugumluk pencere: @(tam_mi, h, p1, p2, p3). Tam degilse (h ya da ardindan gelen uc dugumden biri yok)
// @(false, 0, 0, 0, 0) doner ve dugumler kullanilmaz; cagiran `tam_mi`yi denetler.
fn window_of(h: StrokeQ): @(bool, NIx, NIx, NIx, NIx) = let
    val p1 = next_of(h)
    val p2 = next_of(p1)
    val p3 = next_of(p2)
in
    if (h >= 0) * (p1 >= 0) * (p2 >= 0) * (p3 >= 0) then @(true, h, p1, p2, p3) else @(false, 0, 0, 0, 0)
end

// Olcu n: bas dugumun uzunluk sayaci (n = g_len[h] degismezi); her adim basi bir ilerletir.
// Islenemeyen kalan kuyrugun basini dondurur (bos kuyrukta ~1).
fun process_queue{n:nat} .<n>. (
    gio: !GL_IO | n: int(n),
    tgt: MpTarget,
    brush: int,
    zoom: float,
    h: StrokeQ
): StrokeQ = let
    val @(full, w0, w1, w2, w3) = window_of(h)
in
    if n = 0 then
        h
    else if full then let
        val () = draw_segment(gio | tgt, brush, zoom, w0, w1, w2, w3)
        val () = advance_head(w0, w1, n)
    in
        process_queue(gio | n - 1, tgt, brush, zoom, w1)
    end else
        h
end

// Bos kuyrukta (~1) islenecek segment yoktur.
fn process_from(gio: !GL_IO | tgt: MpTarget, brush: int, zoom: float, h: StrokeQ): StrokeQ =
    if h >= 0 then process_queue(gio | g_len[h], tgt, brush, zoom, h) else h

// --- Dışa Aktarılan Stroke Queue API'si ---
implement stroke_queue_teleport(gio | tgt, brush, x, y) = let
    val saved_tracking = br_get_base_value(brush, SetSlowTracking())
    val () = br_set_base_value(brush, SetSlowTracking(), 0.0f)
    val () = br_reset(brush)
    val () = br_stroke_to(gio | brush, tgt, x, y, 0.0f, 0.0f, 0.0f, 0.0, 1.0f, 0.0f, 0.0f, 0)
    val () = br_new_stroke(brush)
    val () = br_set_base_value(brush, SetSlowTracking(), saved_tracking)
in
    ()
end

implement stroke_queue_start(wx, wy, pressure) =
    make_node(@{x = wx, y = wy, pressure = pressure, time = 0.0}, STROKE_NONE)

implement stroke_queue_step(gio | tgt, brush, zoom, qh, wx, wy, pressure, elapsed) = let
    val pt = @{x = wx, y = wy, pressure = pressure, time = elapsed}
    val q1 = push_queue(queue_of(qh), pt)
in
    process_from(gio | tgt, brush, zoom, q1)
end

// Cizgi sonu: islenebilen segmentler cizilir, kalan (pencereyi dolduramayan) dugumler birakilir.
implement stroke_queue_finish(gio | tgt, brush, zoom, qh) = let
    val q1 = process_from(gio | tgt, brush, zoom, queue_of(qh))
in
    free_queue_from(q1)
end

implement stroke_queue_free(qh) = free_queue_from(queue_of(qh))
