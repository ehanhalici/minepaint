// src/draw_engine/mapping.dats
// Piecewise-linear dynamics curves in a typed structure-of-arrays arena (linear MapArena record owned by the brush
// arena; created by mapping_arena_new, freed by mapping_arena_free). Slot h is fixed per (brush slot, setting) by
// brush.dats bv_slot: no search, no handle, no ownership check (mapping_view.sats). No raw pointers and no casts.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "./minepaint_types.hats"
staload "draw_engine/mapping_view.sats"
staload "sys/nzfloat.sats"

// Ilk degerler eski dosya duzeyindeki tablolarla aynidir.
implement mapping_arena_new() =
    @{
        g_base = arrayptr_make_elt<float>(i2sz(MAPPING_CAPACITY), 0.0f),
        g_used = arrayptr_make_elt<UsedN>(i2sz(MAPPING_CAPACITY), 0),
        g_n = arrayptr_make_elt<CurveN>(i2sz(CURVE_CAPACITY), 0),
        g_x = arrayptr_make_elt<float>(i2sz(POINT_CAPACITY), 0.0f),
        g_y = arrayptr_make_elt<float>(i2sz(POINT_CAPACITY), 0.0f)
    }

implement mapping_arena_free(ms) = let
    val () = arrayptr_free(ms.g_base)
    val () = arrayptr_free(ms.g_used)
    val () = arrayptr_free(ms.g_n)
    val () = arrayptr_free(ms.g_x)
in
    arrayptr_free(ms.g_y)
end

fn curve_slot{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(
    h: int(h),
    j: int(j)
):<> [s:nat | s < CURVE_CAPACITY] int(s) = h * MAPPING_INPUTS + j

fn point_slot
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k)):<> [s:nat | s < POINT_CAPACITY] int(s) =
    (h * MAPPING_INPUTS + j) * MAPPING_CURVE_POINTS + k

fn base_get(h: MapIx, ms: &MapArena):<> float = arrayptr_get_at(ms.g_base, h)

fn base_set(h: MapIx, v: float, ms: &MapArena):<!wrt> void = arrayptr_set_at(ms.g_base, h, v)

fn used_get(h: MapIx, ms: &MapArena):<> UsedN = arrayptr_get_at(ms.g_used, h)

fn used_set(h: MapIx, v: UsedN, ms: &MapArena):<!wrt> void = arrayptr_set_at(ms.g_used, h, v)

fn n_get{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(
    h: int(h),
    j: int(j),
    ms: &MapArena
):<> CurveN = arrayptr_get_at(ms.g_n, curve_slot(h, j))

fn n_set{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(
    h: int(h),
    j: int(j),
    v: CurveN,
    ms: &MapArena
):<!wrt> void = arrayptr_set_at(ms.g_n, curve_slot(h, j), v)

fn x_get
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), ms: &MapArena):<> float =
    arrayptr_get_at(ms.g_x, point_slot(h, j, k))

fn x_set
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), v: float, ms: &MapArena):<!wrt> void =
    arrayptr_set_at(ms.g_x, point_slot(h, j, k), v)

fn y_get
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), ms: &MapArena):<> float =
    arrayptr_get_at(ms.g_y, point_slot(h, j, k))

fn y_set
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), v: float, ms: &MapArena):<!wrt> void =
    arrayptr_set_at(ms.g_y, point_slot(h, j, k), v)

// A fresh mapping matches malloc+memset: counts and coordinates start at 0.
// Tail recursion walks one curve, then the next, so a reused slot cannot
// expose the previous owner's control points.
fnx clear_points
    {h:nat | h < MAPPING_CAPACITY}
    {j,k:nat | j <= MAPPING_INPUTS; k <= MAPPING_CURVE_POINTS}
    .<MAPPING_INPUTS-j,MAPPING_CURVE_POINTS-k>.
(h: int(h), j: int(j), k: int(k), ms: &MapArena):<!wrt> void =
    if j >= MAPPING_INPUTS then
        ()
    else if k >= MAPPING_CURVE_POINTS then
        clear_points(h, j + 1, 0, ms)
    else let
        val () = x_set(h, j, k, 0.0f, ms)
        val () = y_set(h, j, k, 0.0f, ms)
    in
        clear_points(h, j, k + 1, ms)
    end

fnx clear_curves{h:nat | h < MAPPING_CAPACITY}{j:nat | j <= MAPPING_INPUTS} .<MAPPING_INPUTS-j>. (
    h: int(h),
    j: int(j),
    ms: &MapArena
):<!wrt> void =
    if j < MAPPING_INPUTS then let
        val () = n_set(h, j, 0, ms)
    in
        clear_curves(h, j + 1, ms)
    end else
        clear_points(h, 0, 0, ms)

// Yeni egrinin durumu: taban 0, tum egriler bos (malloc+memset esdegeri).
implement minepaint_mapping_init(h, ms) = let
    val () = base_set(h, 0.0f, ms)
    val () = used_set(h, 0, ms)
in
    clear_curves(h, 0, ms)
end

implement minepaint_mapping_set_base_value(h, value, ms) = base_set(h, value, ms)

// Bos olmayan egri sayisi: u <= j <= MAPPING_INPUTS tipte (sayac tasamaz, eksiye inemez). Eski artimli sayac
// (0 <-> 0 olmayan gecislerde +-1) ile ayni degeri verir: tum n yazimlari set_n ve init'ten gecer.
fnx count_used
    {h:nat | h < MAPPING_CAPACITY}
    {j,u:nat | u <= j; j <= MAPPING_INPUTS}
    .<MAPPING_INPUTS-j>.
(h: int(h), j: int(j), u: int(u), ms: &MapArena):<> UsedN =
    if j < MAPPING_INPUTS then (
        if n_get(h, j, ms) > 0 then
            count_used(h, j + 1, u + 1, ms)
        else
            count_used(h, j + 1, u, ms)
    ) else
        u

implement minepaint_mapping_set_n(h, j, n, ms) = let
    val () = n_set(h, j, n, ms)
in
    used_set(h, count_used(h, 0, 0, ms), ms)
end

implement minepaint_mapping_set_point(h, j, k, x, y, ms) = let
    val () = x_set(h, j, k, x, ms)
in
    y_set(h, j, k, y, ms)
end

// den = x1 - x0 != 0: tipte (nzf_diff_test ayni `x0 = x1` korumasini yapar; x0 != x1 ise fark sifir degildir).
// Tek sira farki: x0 != x1 iken fark artik y0 = y1 sinamasindan ve paydan ONCE hesaplanir (ayni islenenler, ayni
// islem; y0 = y1 kolunda kullanilmaz): deger yolu bit bit aynidir.
fn eval_segment(x: float, x0: float, y0: float, x1: float, y1: float):<> float = let
    val @(same_x, den) = nzf_diff_test(x1, x0)
in
    if same_x || (y0 = y1) then
        y0
    else let
        val num =
            g0float_add(g0float_mul(y1, g0float_sub(x, x0)), g0float_mul(y0, g0float_sub(x1, x)))
    in
        nzf_div(num, den)
    end
end

fun find_seg
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {n:nat | n <= MAPPING_CURVE_POINTS}
    {i:nat | i <= n}
    .<n-i>.
(
    h: int(h),
    j: int(j),
    n: int(n),
    x: float,
    i: int(i),
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    ms: &MapArena
):<> @(float, float, float, float) =
    if i < n then (
        if x > x1 then
            find_seg(h, j, n, x, i + 1, x1, y1, x_get(h, j, i, ms), y_get(h, j, i, ms), ms)
        else
            @(x0, y0, x1, y1)
    ) else
        @(x0, y0, x1, y1)

// n tipte CurveN: 0 ya da >= 2 (tek noktali egri temsil edilemez), bu yuzden arama 2. noktadan baslar.
fn eval_curve{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(
    h: int(h),
    j: int(j),
    x: float,
    ms: &MapArena
):<> float = let
    val n = n_get(h, j, ms)
in
    if n <= 0 then
        0.0f
    else let
        val x0 = x_get(h, j, 0, ms)
        val y0 = y_get(h, j, 0, ms)
        val x1 = x_get(h, j, 1, ms)
        val y1 = y_get(h, j, 1, ms)
        val @(sx0, sy0, sx1, sy1) = find_seg(h, j, n, x, 2, x0, y0, x1, y1, ms)
    in
        eval_segment(x, sx0, sy0, sx1, sy1)
    end
end

fnx sum_inputs{h:nat | h < MAPPING_CAPACITY}{j:nat | j <= MAPPING_INPUTS} .<MAPPING_INPUTS-j>. (
    h: int(h),
    data: &(@[float][MAPPING_INPUTS]),
    j: int(j),
    acc: float,
    ms: &MapArena
):<> float =
    if j >= MAPPING_INPUTS then
        acc
    else let
        val y = eval_curve(h, j, data[j], ms)
    in
        sum_inputs(h, data, j + 1, g0float_add(acc, y), ms)
    end

implement minepaint_mapping_calculate(h, data, ms) = let
    val base = base_get(h, ms)
in
    if used_get(h, ms) = 0 then
        base
    else
        sum_inputs(h, data, 0, base, ms)
end
