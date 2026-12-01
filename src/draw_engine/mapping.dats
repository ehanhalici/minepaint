// src/draw_engine/mapping.dats
// Piecewise-linear dynamics curves in a typed structure-of-arrays arena (linear MapArena record owned by the brush
// arena; created by mapping_arena_new, freed by mapping_arena_free). A mapping is an abstract integer handle
// (MappingId). No raw pointers and no casts.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "./minepaint_types.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "draw_engine/mapping_view.sats"

// Arena dogrusal MapArena kaydidir (mapping_view.sats; sahibi firca arenasi); tutamac / girdi / nokta indeksleri
// tipli, erisim kanitli.
typedef MIx = Ix(MAPPING_CAPACITY)
typedef JIx = Ix(MAPPING_INPUTS)

// Ilk degerler eski dosya duzeyindeki tablolarla aynidir.
implement mapping_arena_new() = @{
    g_alive = arrayptr_make_elt<int>(i2sz(MAPPING_CAPACITY), 0),
    g_claim = arrayptr_make_elt<int>(i2sz(MAPPING_CAPACITY), 0),
    g_base = arrayptr_make_elt<float>(i2sz(MAPPING_CAPACITY), 0.0f),
    g_inputs = arrayptr_make_elt<int>(i2sz(MAPPING_CAPACITY), 0),
    g_used = arrayptr_make_elt<int>(i2sz(MAPPING_CAPACITY), 0),
    g_n = arrayptr_make_elt<int>(i2sz(CURVE_CAPACITY), 0),
    g_x = arrayptr_make_elt<float>(i2sz(POINT_CAPACITY), 0.0f),
    g_y = arrayptr_make_elt<float>(i2sz(POINT_CAPACITY), 0.0f)
}

implement mapping_arena_free(ms) = let
    val () = arrayptr_free(ms.g_alive)
    val () = arrayptr_free(ms.g_claim)
    val () = arrayptr_free(ms.g_base)
    val () = arrayptr_free(ms.g_inputs)
    val () = arrayptr_free(ms.g_used)
    val () = arrayptr_free(ms.g_n)
    val () = arrayptr_free(ms.g_x)
in
    arrayptr_free(ms.g_y)
end

fn curve_slot{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(
    h: int(h),
    j: int(j)
): [s:nat | s < CURVE_CAPACITY] int(s) = h * MAPPING_INPUTS + j

fn point_slot
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k)): [s:nat | s < POINT_CAPACITY] int(s) =
    (h * MAPPING_INPUTS + j) * MAPPING_CURVE_POINTS + k

fn alive_get(h: MIx, ms: &MapArena): bool = arrayptr_get_at(ms.g_alive, h) != 0

fn claim_get(h: MIx, ms: &MapArena): bool = arrayptr_get_at(ms.g_claim, h) != 0

fn claim_mark(h: MIx, ms: &MapArena): void = arrayptr_set_at(ms.g_claim, h, 1)

fn claim_clear(h: MIx, ms: &MapArena): void = arrayptr_set_at(ms.g_claim, h, 0)

fn alive_mark(h: MIx, ms: &MapArena): void = arrayptr_set_at(ms.g_alive, h, 1)

fn alive_clear(h: MIx, ms: &MapArena): void = arrayptr_set_at(ms.g_alive, h, 0)

fn base_get(h: MIx, ms: &MapArena): float = arrayptr_get_at(ms.g_base, h)

fn base_set(h: MIx, v: float, ms: &MapArena): void = arrayptr_set_at(ms.g_base, h, v)

fn inputs_get(h: MIx, ms: &MapArena): int = arrayptr_get_at(ms.g_inputs, h)

fn inputs_set(h: MIx, v: int, ms: &MapArena): void = arrayptr_set_at(ms.g_inputs, h, v)

fn used_get(h: MIx, ms: &MapArena): int = arrayptr_get_at(ms.g_used, h)

fn used_set(h: MIx, v: int, ms: &MapArena): void = arrayptr_set_at(ms.g_used, h, v)

fn n_get{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(h: int(h), j: int(j), ms: &MapArena): int =
    arrayptr_get_at(ms.g_n, curve_slot(h,j))

fn n_set{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(
    h: int(h),
    j: int(j),
    v: int,
    ms: &MapArena
): void = arrayptr_set_at(ms.g_n, curve_slot(h,j), v)

fn x_get
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), ms: &MapArena): float = arrayptr_get_at(ms.g_x, point_slot(h,j,k))

fn x_set
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), v: float, ms: &MapArena): void = arrayptr_set_at(ms.g_x, point_slot(h,j,k), v)

fn y_get
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), ms: &MapArena): float = arrayptr_get_at(ms.g_y, point_slot(h,j,k))

fn y_set
    {h:nat | h < MAPPING_CAPACITY}
    {j:nat | j < MAPPING_INPUTS}
    {k:nat | k < MAPPING_CURVE_POINTS}
(h: int(h), j: int(j), k: int(k), v: float, ms: &MapArena): void = arrayptr_set_at(ms.g_y, point_slot(h,j,k), v)

// Bos yuva arar (olcu: MAPPING_CAPACITY - i). Arena dolu ise olumcul (anth_die; sessiz MAPPING_NONE donulmez).
// Egrileri yalniz fircalar ayirir (firca basina 65) ve brush.dats brush_arenas_fit BRUSH_CAP * 65 <=
// MAPPING_CAPACITY'yi derleme zamaninda kanitlar: arena ancak egri sizintisi (tasarim ihlali) ile dolar.
fnx find_free_slot{i:nat | i <= MAPPING_CAPACITY} .<MAPPING_CAPACITY-i>. (i: int(i), ms: &MapArena): MIx =
    if i >= MAPPING_CAPACITY then
        anth_die_flat<MIx>(DieContractViolation())
    else if alive_get(i, ms) then
        find_free_slot(i + 1, ms)
    else
        i

// A fresh mapping matches malloc+memset: counts and coordinates start at 0.
// Tail recursion walks one curve, then the next, so a reused slot cannot
// expose the previous owner's control points.
fnx clear_points
    {h:nat | h < MAPPING_CAPACITY}
    {j,k:nat | j <= MAPPING_INPUTS; k <= MAPPING_CURVE_POINTS}
    .<MAPPING_INPUTS-j,MAPPING_CURVE_POINTS-k>.
(h: int(h), j: int(j), k: int(k), ms: &MapArena): void =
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
): void =
    if j < MAPPING_INPUTS then let
        val () = n_set(h, j, 0, ms)
    in
        clear_curves(h, j + 1, ms)
    end else
        clear_points(h, 0, 0, ms)

// Yeni egrinin durumu: taban 0, tum egriler bos (malloc+memset esdegeri).
fn mapping_init(h: MIx, inputs: int, ms: &MapArena): void = let
    val () = alive_mark(h, ms)
    val () = base_set(h, 0.0f, ms)
    val () = inputs_set(h, inputs, ms)
    val () = used_set(h, 0, ms)
in
    clear_curves(h, 0, ms)
end

// Kanit uretimi/tuketimi sys/capability.sats cap_mint/cap_burn ile; CAP_AUTH_MAPPING yalniz burada acik oldugu
// icin MAP_LIVE baska modulde uretilemez (tip hatasi). Yalniz minepaint_mapping_new ve _claim uretir.
assume CAP_AUTH_MAPPING = unit_p

// Egri tutamacinin temsili (draw_engine/mapping_view.sats): statik indeksi tasiyan int. Yalniz bu dosyada acik.
assume MappingId(h:int) = int(h)

implement mapping_none() = MAPPING_NONE

implement mapping_is_some(m) = m >= 0

implement minepaint_mapping_new(inputs, ms) = let
    val h = find_free_slot(0, ms)
    val () = mapping_init(h, inputs, ms)
in
    (cap_mint(OWN_MAPPING(), unit_p()) | h)
end

implement minepaint_mapping_free(pf | h, ms) = let
    prval () = cap_burn(OWN_MAPPING(), unit_p(), pf)
    val () = claim_clear(h, ms)
in
    alive_clear(h, ms)
end

implement minepaint_mapping_stash(pf | h, ms) = let
    prval () = cap_burn(OWN_MAPPING(), unit_p(), pf)
    val () = claim_clear(h, ms)
in
    h
end

fn claim_free_slot(h: MIx, ms: &MapArena): [ok:bool][h2:nat | h2 < MAPPING_CAPACITY] (
    option_v(MAP_LIVE(h2), ok) | bool(ok),
    int(h2)
) =
    // Cift claim engeli: egri zaten odunc alinmissa kanit bir daha uretilmez.
    if alive_get(h, ms) * not(claim_get(h, ms)) then let
        val () = claim_mark(h, ms)
    in
        (Some_v(cap_mint(OWN_MAPPING(), unit_p())) | true, h)
    end else
        (None_v() | false, h)

implement minepaint_mapping_claim(raw, ms) = let
    val @(ok, h) = ix_try(raw, MAPPING_CAPACITY)
in
    if ok then
        claim_free_slot(h, ms)
    else
        (None_v() | false, h)
end

implement minepaint_mapping_get_base_value(pf | h, ms) = base_get(h, ms)

implement minepaint_mapping_set_base_value(pf | h, value, ms) = base_set(h, value, ms)

fn update_used_count(h: MIx, old_n: int, new_n: int, ms: &MapArena): void = let
    val cur_used = used_get(h, ms)
    val updated =
        if (new_n != 0) && (old_n = 0) then
            cur_used + 1
        else if (new_n = 0) && (old_n != 0) then
            cur_used - 1
        else
            cur_used
in
    used_set(h, updated, ms)
end

// Girdi indeksi: aralik disi veya tanimli girdi sayisini asan indeks sozlesme ihlalidir.
fn input_parse(h: MIx, input: int, ms: &MapArena): JIx = let
    val @(ok, j) = ix_try(input, MAPPING_INPUTS)
in
    if ok * (input < inputs_get(h, ms)) then
        j
    else
        anth_die_flat<JIx>(DieContractViolation())
end

implement minepaint_mapping_set_n(pf | h, input, n, ms) = let
    val j = input_parse(h, input, ms)
    val () = anth_require((n >= 0) && (n <= MAPPING_CURVE_POINTS) && (n != 1))
    val () = update_used_count(h, n_get(h, j, ms), n, ms)
in
    n_set(h, j, n, ms)
end


// Nokta indeksi: 0 <= index < egrinin nokta sayisi (<= MAPPING_CURVE_POINTS).
fn point_parse(h: MIx, j: JIx, index: int, ms: &MapArena): Ix(MAPPING_CURVE_POINTS) = let
    val @(ok, k) = ix_try(index, MAPPING_CURVE_POINTS)
in
    if ok * (index < n_get(h, j, ms)) then
        k
    else
        anth_die_flat<Ix(MAPPING_CURVE_POINTS)>(DieContractViolation())
end

implement minepaint_mapping_set_point(pf | h, input, index, x, y, ms) = let
    val j = input_parse(h, input, ms)
    val k = point_parse(h, j, index, ms)
    val () = x_set(h, j, k, x, ms)
in
    y_set(h, j, k, y, ms)
end

implement minepaint_mapping_get_point(pf | h, input, index, x, y, ms) = let
    val j = input_parse(h, input, ms)
    val k = point_parse(h, j, index, ms)
    val () = x := x_get(h, j, k, ms)
in
    y := y_get(h, j, k, ms)
end

implement minepaint_mapping_is_constant(pf | h, ms) = used_get(h, ms) = 0


fn eval_segment(x: float, x0: float, y0: float, x1: float, y1: float): float =
    if (x0 = x1) || (y0 = y1) then
        y0
    else let
        val num =
            g0float_add(g0float_mul(y1, g0float_sub(x, x0)), g0float_mul(y0, g0float_sub(x1, x)))
        val den = g0float_sub(x1, x0)
    in
        g0float_div(num, den)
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
): @(float, float, float, float) =
    if i < n then (
        if x > x1 then
            find_seg(h, j, n, x, i + 1, x1, y1, x_get(h, j, i, ms), y_get(h, j, i, ms), ms)
        else
            @(x0, y0, x1, y1)
    ) else
        @(x0, y0, x1, y1)

// n_get <= MAPPING_CURVE_POINTS set_n sozlesmesiyle saglanir; asan bozuk deger sozlesme ihlalidir.
fn curve_count(h: MIx, j: JIx, ms: &MapArena): Ix(MAPPING_CURVE_POINTS + 1) = let
    val @(ok, n) = ix_try(n_get(h, j, ms), MAPPING_CURVE_POINTS + 1)
in
    if ok then
        n
    else
        anth_die_flat<Ix(MAPPING_CURVE_POINTS + 1)>(DieContractViolation())
end

// Kullanilan girdi sayisi 0..MAPPING_INPUTS: update_used_count yalniz 0 <-> 0 olmayan gecislerde
// birer adim oynatir; asan/negatif deger sayac sozlesmesinin ihlalidir.
fn used_count(h: MIx, ms: &MapArena): Ix(MAPPING_INPUTS + 1) = let
    val @(ok, u) = ix_try(used_get(h, ms), MAPPING_INPUTS + 1)
in
    if ok then
        u
    else
        anth_die_flat<Ix(MAPPING_INPUTS + 1)>(DieContractViolation())
end

fn eval_curve{h:nat | h < MAPPING_CAPACITY}{j:nat | j < MAPPING_INPUTS}(
    h: int(h),
    j: int(j),
    x: float,
    ms: &MapArena
): float = let
    val n = curve_count(h, j, ms)
in
    if n <= 0 then
        0.0f
    else if n < 2 then
        y_get(h, j, 0, ms)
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

implement minepaint_mapping_get_n(pf | h, input, ms) = curve_count(h, input_parse(h, input, ms), ms)

implement minepaint_mapping_get_inputs_used_n(pf | h, ms) = used_count(h, ms)

fnx sum_inputs{h:nat | h < MAPPING_CAPACITY}{j:nat | j <= MAPPING_INPUTS} .<MAPPING_INPUTS-j>. (
    h: int(h),
    data: &(@[float][MAPPING_INPUTS]),
    j: int(j),
    num_in: int,
    acc: float,
    ms: &MapArena
): float =
    if j >= MAPPING_INPUTS then
        acc
    else if j >= num_in then
        acc
    else let
        val y = eval_curve(h, j, data[j], ms)
    in
        sum_inputs(h, data, j + 1, num_in, g0float_add(acc, y), ms)
    end

implement minepaint_mapping_calculate(pf | h, data, ms) = let
    val base = base_get(h, ms)
in
    if used_get(h, ms) = 0 then
        base
    else
        sum_inputs(h, data, 0, inputs_get(h, ms), base, ms)
end

implement minepaint_mapping_calculate_single_input(pf | h, input, ms) = let
    var buf: @[float][MAPPING_INPUTS] = @[float][MAPPING_INPUTS] (0.0f)
    val () = buf[0] := input
in
    minepaint_mapping_calculate(pf | h, buf, ms)
end
