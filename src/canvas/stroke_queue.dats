// src/canvas/stroke_queue.dats
// The spline window is an integer handle into a node arena (linear StrokeArena record owned by the canvas arena).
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
// "gecersiz numarada okuma 0 / yazma etkisiz" dali yoktur. Kuyruk tutamaci (canvas kaydindaki StrokeQ) yalniz
// giriste queue_of ile BIR kez yasayan dugum olarak denetlenir.
typedef NIx = Ix(STROKE_CAP)

// Dugum arenasi StrokeArena kaydidir (stroke_queue.sats); ilk degerler eski dosya duzeyindeki tablolarla aynidir.
implement stroke_arena_new() = @{
    g_alive = arrayptr_make_elt<int>(i2sz(STROKE_CAP), 0),
    g_x = arrayptr_make_elt<float>(i2sz(STROKE_CAP), 0.0f),
    g_y = arrayptr_make_elt<float>(i2sz(STROKE_CAP), 0.0f),
    g_p = arrayptr_make_elt<float>(i2sz(STROKE_CAP), 0.0f),
    g_t = arrayptr_make_elt<double>(i2sz(STROKE_CAP), 0.0),
    g_next = arrayptr_make_elt<StrokeQ>(i2sz(STROKE_CAP), STROKE_NONE),
    g_len = arrayptr_make_elt<Nat>(i2sz(STROKE_CAP), 0),
    g_fresh = 0,
    g_nfree = 0,
    g_free = arrayptr_make_elt<NIx>(i2sz(STROKE_CAP), 0)
}

implement stroke_arena_free(qs) = let
    val () = arrayptr_free(qs.g_alive)
    val () = arrayptr_free(qs.g_x)
    val () = arrayptr_free(qs.g_y)
    val () = arrayptr_free(qs.g_p)
    val () = arrayptr_free(qs.g_t)
    val () = arrayptr_free(qs.g_next)
    val () = arrayptr_free(qs.g_len)
in
    arrayptr_free(qs.g_free)
end

// Disaridan (canvas kaydi) gelen tutamac aralik tiplidir (StrokeQ); burada yalniz yasadigi denetlenir. ~1 "bos
// kuyruk"tur. Negatif olmayan deger bu modulun dondurdugu yasayan bir bas dugum olmalidir: birakilmis dugum canvas
// sozlesmesinin ihlalidir (kullanim-sonrasi-birakma) ve belirleyici durur.
fn queue_of(h: StrokeQ, qs: &StrokeArena): StrokeQ =
    if h < 0 then
        STROKE_NONE
    else if arrayptr_get_at(qs.g_alive, h) != 0 then
        h
    else
        anth_die_flat<StrokeQ>(DieContractViolation())

fn point_of(e: NIx, qs: &StrokeArena): input_point = @{x = arrayptr_get_at(qs.g_x, e), y = arrayptr_get_at(qs.g_y, e), pressure = arrayptr_get_at(qs.g_p, e), time = arrayptr_get_at(qs.g_t, e)}

fn store_point(e: NIx, pt: input_point, qs: &StrokeArena): void = let
    val () = arrayptr_set_at(qs.g_x, e, pt.x)
    val () = arrayptr_set_at(qs.g_y, e, pt.y)
    val () = arrayptr_set_at(qs.g_p, e, pt.pressure)
in
    arrayptr_set_at(qs.g_t, e, pt.time)
end

// Bos kuyrugun ardili yine bos kuyruktur (~1 tipli "yok"tur, varsayilan deger degil).
fn next_of(q: StrokeQ, qs: &StrokeArena): StrokeQ = if q >= 0 then arrayptr_get_at(qs.g_next, q) else STROKE_NONE

// Sonuc @(bulundu_mu, dugum): bos yuva yoksa @(false, 0); karari cagiran (make_node) verir.
fn alloc_recycled_node(qs: &StrokeArena): @(bool, NIx) = let
    val n = qs.g_nfree - 1
    val () = qs.g_nfree := n
    val @(ok, i) = ix_try(n, STROKE_CAP)
in
    if ok then @(true, arrayptr_get_at(qs.g_free, i)) else @(false, 0)
end

fn alloc_fresh_node(qs: &StrokeArena): @(bool, NIx) = let
    val n = qs.g_fresh
    val @(ok, i) = ix_try(n, STROKE_CAP)
in
    if ok then (qs.g_fresh := n + 1; @(true, i)) else @(false, 0)
end

fn alloc_node(qs: &StrokeArena): @(bool, NIx) =
    if qs.g_nfree > 0 then alloc_recycled_node(qs) else alloc_fresh_node(qs)

// Yalniz yasayan dugum birakilir ve her dugum yiginda en cok bir kez bulunur: yigin (g_nfree) STROKE_CAP'i
// asamaz. Asarsa (cift birakma) tasarim ihlalidir; eskiden dugum sessizce sizdiriliyordu.
fn recycle_node(e: NIx, qs: &StrokeArena): void = let
    val n = qs.g_nfree
    val @(ok, top) = ix_try(n, STROKE_CAP)
    val () = arrayptr_set_at(qs.g_alive, e, 0)
    val () = arrayptr_set_at(qs.g_next, e, STROKE_NONE)
    val () = arrayptr_set_at(qs.g_len, e, 0)
in
    if ok then (arrayptr_set_at(qs.g_free, top, e); qs.g_nfree := n + 1) else anth_die_void(DieContractViolation())
end

// Dugum havuzu tukenmesi tasarim ihlalidir: her adimda kuyruk en fazla 3 dugume islenir ve cizgi sonunda
// tamamen birakilir, yani STROKE_CAP'e ancak bir sizinti ile ulasilir.
fn make_node(pt: input_point, nxt: StrokeQ, qs: &StrokeArena): NIx = let
    val @(ok, h0) = alloc_node(qs)
    val h = (if ok then h0 else anth_die_flat<NIx>(DieAllocFailed())): NIx
    val () = store_point(h, pt, qs)
    val () = arrayptr_set_at(qs.g_next, h, nxt)
    val () = arrayptr_set_at(qs.g_len, h, 1)
    val () = arrayptr_set_at(qs.g_alive, h, 1)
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
fun free_nodes{n:nat} .<n>. (n: int(n), h: StrokeQ, qs: &StrokeArena): void =
    if (n > 0) * (h >= 0) then let
        val nxt = arrayptr_get_at(qs.g_next, h)
        val () = recycle_node(h, qs)
    in
        free_nodes(n - 1, nxt, qs)
    end else
        ()

// Bos kuyrukta (h = ~1) birakilacak dugum yoktur.
fn free_queue_from(h: StrokeQ, qs: &StrokeArena): void = if h >= 0 then free_nodes(arrayptr_get_at(qs.g_len, h), h, qs)

// n - 1 adim ilerleyerek kuyrugun son dugumune varir (n = bas dugumun uzunluk sayaci; olcu n). Zincir daha
// once biterse (~1) son gercek dugumde durur: sonuc her zaman yasayan bir dugumdur.
fun walk_to_tail{n:nat} .<n>. (n: int(n), h: NIx, qs: &StrokeArena): NIx =
    if n > 1 then let
        val nx = arrayptr_get_at(qs.g_next, h)
    in
        if nx >= 0 then walk_to_tail(n - 1, nx, qs) else h
    end else
        h

fn append_node(h: NIx, pt: input_point, qs: &StrokeArena): StrokeQ = let
    val len = arrayptr_get_at(qs.g_len, h)
    val tail = walk_to_tail(len, h, qs)
    val node = make_node(pt, STROKE_NONE, qs)
    val () = arrayptr_set_at(qs.g_next, tail, node)
    val () = arrayptr_set_at(qs.g_len, h, len + 1)
in
    h
end

// Bos kuyruk (~1) yeni bas dugumle baslar; dolu kuyrukta nokta sona eklenir.
fn push_queue(h: StrokeQ, pt: input_point, qs: &StrokeArena): StrokeQ =
    if h >= 0 then append_node(h, pt, qs) else make_node(pt, STROKE_NONE, qs)

// --- Motora Çizim Gönderme ---
// Katmani olmayan hedefte (layer_none) motor cagrilmaz.
fn send_stroke_to_engine(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushRef,
    zoom: float,
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    ba: !BrushArena,
    la: !LayerArena
): void =
    if layer_is_some(tgt.layer) then
        br_stroke_to(gio | brush, tgt, x, y, pressure, 0.0f, 0.0f, dtime, zoom, 0.0f, 0.0f, 0, ba, la)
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
    brush: BrushRef,
    zoom: float,
    p0: input_point,
    p1: input_point,
    p2: input_point,
    p3: input_point,
    steps: int(st),
    sub_dtime: double,
    i: int(i),
    ba: !BrushArena,
    la: !LayerArena
): void =
    if i <= steps then let
        val t = f_div(i2f(i), i2f(steps))
        val p = interpolate_cubic(t, p0, p1, p2, p3)
        val () = send_stroke_to_engine(gio | tgt, brush, zoom, p.x, p.y, p.pressure, sub_dtime, ba, la)
    in
        emit_spline_steps(gio | tgt, brush, zoom, p0, p1, p2, p3, steps, sub_dtime, i + 1, ba, la)
    end else
        ()

// --- Spline Kuyruğunu İşleme ---
// Spline: h, p1, p2, p3 penceresinde p1 -> p2 segmentinin alt adimlarini motora gonderir (kuyruga dokunmaz).
fn draw_segment(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushRef,
    zoom: float,
    h: NIx,
    p1: NIx,
    p2: NIx,
    p3: NIx,
    qs: &StrokeArena,
    ba: !BrushArena,
    la: !LayerArena
): void = let
    val p1v = point_of(p1, qs)
    val p2v = point_of(p2, qs)
    val total_dtime_raw = p2v.time - p1v.time
    val total_dtime =
        if total_dtime_raw <= 0.0001 then
            0.0001
        else
            total_dtime_raw
    val @(steps, sub_dtime) = calc_step_count(g0float2float_double_float(total_dtime), p1v, p2v)
in
    emit_spline_steps(gio | tgt, brush, zoom, point_of(h, qs), p1v, p2v, point_of(p3, qs), steps, sub_dtime, 1, ba, la)
end

// Kuyruk: bas dugumu birakir, p1 yeni bas olur (uzunluk n -> n - 1).
fn advance_head{n:pos}(h: NIx, p1: NIx, n: int(n), qs: &StrokeArena): void = let
    val () = arrayptr_set_at(qs.g_len, p1, n - 1)
in
    recycle_node(h, qs)
end

// Dort dugumluk pencere: @(tam_mi, h, p1, p2, p3). Tam degilse (h ya da ardindan gelen uc dugumden biri yok)
// @(false, 0, 0, 0, 0) doner ve dugumler kullanilmaz; cagiran `tam_mi`yi denetler.
fn window_of(h: StrokeQ, qs: &StrokeArena): @(bool, NIx, NIx, NIx, NIx) = let
    val p1 = next_of(h, qs)
    val p2 = next_of(p1, qs)
    val p3 = next_of(p2, qs)
in
    if (h >= 0) * (p1 >= 0) * (p2 >= 0) * (p3 >= 0) then @(true, h, p1, p2, p3) else @(false, 0, 0, 0, 0)
end

// Olcu n: bas dugumun uzunluk sayaci (n = g_len[h] degismezi); her adim basi bir ilerletir.
// Islenemeyen kalan kuyrugun basini dondurur (bos kuyrukta ~1).
fun process_queue{n:nat} .<n>. (
    gio: !GL_IO | n: int(n),
    tgt: MpTarget,
    brush: BrushRef,
    zoom: float,
    h: StrokeQ,
    qs: &StrokeArena,
    ba: !BrushArena,
    la: !LayerArena
): StrokeQ = let
    val @(full, w0, w1, w2, w3) = window_of(h, qs)
in
    if n = 0 then
        h
    else if full then let
        val () = draw_segment(gio | tgt, brush, zoom, w0, w1, w2, w3, qs, ba, la)
        val () = advance_head(w0, w1, n, qs)
    in
        process_queue(gio | n - 1, tgt, brush, zoom, w1, qs, ba, la)
    end else
        h
end

// Bos kuyrukta (~1) islenecek segment yoktur.
fn process_from(gio: !GL_IO | tgt: MpTarget, brush: BrushRef, zoom: float, h: StrokeQ, qs: &StrokeArena, ba: !BrushArena, la: !LayerArena): StrokeQ =
    if h >= 0 then process_queue(gio | arrayptr_get_at(qs.g_len, h), tgt, brush, zoom, h, qs, ba, la) else h

// --- Dışa Aktarılan Stroke Queue API'si ---
implement stroke_queue_teleport(gio | tgt, brush, x, y, ba, la) = let
    val saved_tracking = br_get_base_value(brush, SetSlowTracking(), ba)
    val () = br_set_base_value(brush, SetSlowTracking(), 0.0f, ba)
    val () = br_reset(brush, ba)
    val () = br_stroke_to(gio | brush, tgt, x, y, 0.0f, 0.0f, 0.0f, 0.0, 1.0f, 0.0f, 0.0f, 0, ba, la)
    val () = br_new_stroke(brush, ba)
    val () = br_set_base_value(brush, SetSlowTracking(), saved_tracking, ba)
in
    ()
end

implement stroke_queue_start(wx, wy, pressure, qs) =
    make_node(@{x = wx, y = wy, pressure = pressure, time = 0.0}, STROKE_NONE, qs)

implement stroke_queue_step(gio | tgt, brush, zoom, qh, wx, wy, pressure, elapsed, qs, ba, la) = let
    val pt = @{x = wx, y = wy, pressure = pressure, time = elapsed}
    val q1 = push_queue(queue_of(qh, qs), pt, qs)
in
    process_from(gio | tgt, brush, zoom, q1, qs, ba, la)
end

// Cizgi sonu: islenebilen segmentler cizilir, kalan (pencereyi dolduramayan) dugumler birakilir.
implement stroke_queue_finish(gio | tgt, brush, zoom, qh, qs, ba, la) = let
    val q1 = process_from(gio | tgt, brush, zoom, queue_of(qh, qs), qs, ba, la)
in
    free_queue_from(q1, qs)
end

implement stroke_queue_free(qh, qs) = free_queue_from(queue_of(qh, qs), qs)
