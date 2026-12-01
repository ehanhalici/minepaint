// src/draw_engine/brush.dats
// Brush records live in an arena. main.dats initialises this file at startup.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "./minepaint_types.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "draw_engine/brush_view.sats"

staload "./settings.dats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/state_id.sats"
staload "draw_engine/input_id.sats"
staload "draw_engine/surface_target.sats"
staload "canvas/gl_surface.sats"
staload "draw_engine/helpers.sats"
staload "sys/libc.sats"
staload "draw_engine/rng.sats"
staload "draw_engine/brush_settings.sats"
staload "draw_engine/brush_load.sats"
staload "draw_engine/mapping_view.sats"
staload "draw_engine/brush_internal.sats"
#include "./brushsettings_gen.hats"

#define RNG_NONE (~1)
#define ST_N 44
#define BV_N MINEPAINT_BRUSH_SETTINGS_COUNT
#define ST_SLOTS (BRUSH_CAP * ST_N)
#define BV_SLOTS (BRUSH_CAP * BV_N)

// Arena kapasitelerinin iliskisi DERLEME ZAMANI olgusudur: her firca BV_N (= ayar sayisi) egri ayirir
// (alloc_mappings) ve BRUSH_CAP firca ayni anda yasayabilir; egri arenasi (mapping_view.sats MAPPING_CAPACITY)
// hepsine yetmezse find_free_slot olumcul durur. Firca basina en cok bir rng uretecidir (jitter_rng), rng
// arenasi (rng.sats RNG_CAP) da BRUSH_CAP'e yetmelidir. Esitsizliklerden biri bozulursa bu tanim
// `unsolved constraint` ile derlenmez (kapasiteler yeniden ayrisamaz).
prfn brush_arenas_fit(): [BRUSH_CAP * BV_N <= MAPPING_CAPACITY; BRUSH_CAP <= RNG_CAP] void = ()

// E.3: arenalar `arrayref`. Icerideki tum islevler BIx + tipli ayar/durum indeksi (SettingIx / state_ix) alir
// ve yeniden denetlemez. Katalog yukleme ve motor yolu BRUSH_LIVE kaniti tasir (yasayan firca; ayristirma yok).
// Kanitsiz ham int tutamac yalniz C'ye acik draw_engine_brush_free/get_state/set_state'te kalir: orada BIR
// kez `live_brush` ile ayristirilir ve ret tipli sonuc olarak doner (sessiz varsayilan/etkisiz yazma yok).
typedef BIx = Ix(BRUSH_CAP)

// Firca yuvasinin rng'si: RNG_NONE (~1, henuz yok) ya da yasayan rng tutamaci.
typedef RngSlot = [r:int | r >= ~1; r < RNG_CAP] int(r)

val g_alive = arrayref_make_elt<int>(i2sz(BRUSH_CAP), 0)
val g_reset = arrayref_make_elt<int>(i2sz(BRUSH_CAP), 0)
val g_claim = arrayref_make_elt<int>(i2sz(BRUSH_CAP), 0)
val g_rng = arrayref_make_elt<RngSlot>(i2sz(BRUSH_CAP), RNG_NONE)
val g_state = arrayref_make_elt<float>(i2sz(ST_SLOTS), 0.0f)
val g_base = arrayref_make_elt<float>(i2sz(BV_SLOTS), 0.0f)
val g_val = arrayref_make_elt<float>(i2sz(BV_SLOTS), 0.0f)
val g_map = arrayref_make_elt<int>(i2sz(BV_SLOTS), 0)
val g_fresh = ref<int>(0)
val g_nfree = ref<int>(0)
val g_free = arrayref_make_elt<BIx>(i2sz(BRUSH_CAP), 0)

fn st_slot{h:nat | h < BRUSH_CAP}{i:nat | i < ST_N}(
    h: int(h),
    i: int(i)
): [s:nat | s < ST_SLOTS] int(s) = h * ST_N + i

fn bv_slot{h:nat | h < BRUSH_CAP}{i:nat | i < BV_N}(
    h: int(h),
    i: int(i)
): [s:nat | s < BV_SLOTS] int(s) = h * BV_N + i

// --- Sinir: ham tutamac ayristirma ---

// Yasayan fircanin tipli indeksi: @(yasiyor_mu, indeks). Indeks her zaman aralik icindedir.
fn live_brush(h: int): @(bool, BIx) = let
    val @(ok, b) = ix_try(h, BRUSH_CAP)
in
    @(ok * (g_alive[b] != 0), b)
end

fn brush_claimed(b: BIx): bool = g_claim[b] != 0

// --- Yuva yonetimi (serbest liste) ---

// Bos yuva: once geri donusum yigini, sonra hic kullanilmamis yuvalar. Hepsi doluysa olumcul
// (eski anth_require(h >= 0) ile ayni cikis).
fn alloc_brush(): BIx = let
    val @(has_free, top) = ix_try(!g_nfree - 1, BRUSH_CAP)
in
    if has_free then (!g_nfree := top; g_free[top])
    else let
        val @(has_fresh, n) = ix_try(!g_fresh, BRUSH_CAP)
    in
        if has_fresh then (!g_fresh := n + 1; n) else anth_die_flat<BIx>(DieContractViolation())
    end
end

// Yalniz yasayan firca geri donusturulur (sinir live_brush ile denetler): yasayan + yigindaki + hic
// kullanilmamis yuvalarin toplami BRUSH_CAP oldugundan yiginda her zaman yer vardir; yoksa tasarim ihlali.
fn recycle_brush(b: BIx): void = let
    val @(ok, top) = ix_try(!g_nfree, BRUSH_CAP)
in
    if ok then (g_free[top] := b; g_alive[b] := 0; !g_nfree := top + 1)
    else anth_die_void(DieContractViolation())
end

// --- Tipli erisimciler (indeksler derleme zamaninda sinirli; calisma zamani denetimi yok) ---

fn st_get(b: BIx, id: BrushState): float = g_state[st_slot(b, state_ix(id))]

fn st_set(b: BIx, id: BrushState, v: float): void = g_state[st_slot(b, state_ix(id))] := v

fn base_get(b: BIx, i: SettingIx): float = g_base[bv_slot(b, i)]

fn base_set(b: BIx, i: SettingIx, v: float): void = g_base[bv_slot(b, i)] := v

fn val_get(b: BIx, i: SettingIx): float = g_val[bv_slot(b, i)]

fn val_set(b: BIx, i: SettingIx, v: float): void = g_val[bv_slot(b, i)] := v

fn map_get(b: BIx, i: SettingIx): int = g_map[bv_slot(b, i)]

fn map_set(b: BIx, i: SettingIx, m: int): void = g_map[bv_slot(b, i)] := m

fn base_of(b: BIx, id: SettingId): float = base_get(b, setting_ix(id))

fn val_of(b: BIx, id: SettingId): float = val_get(b, setting_ix(id))

fn reset_pending(b: BIx): bool = g_reset[b] != 0

fn reset_mark(b: BIx): void = g_reset[b] := 1

fn reset_clear(b: BIx): void = g_reset[b] := 0

fn rng_get(b: BIx): RngSlot = g_rng[b]

fn rng_set(b: BIx, r: RngSlot): void = g_rng[b] := r

fun zero_state{i:nat | i <= ST_N} .<ST_N-i>. (b: BIx, i: int(i)): void =
    if i < ST_N then let
        val () = g_state[st_slot(b, i)] := 0.0f
    in
        zero_state(b, i + 1)
    end else
        ()

fun zero_base{i:nat | i <= BV_N} .<BV_N-i>. (b: BIx, i: int(i)): void =
    if i < BV_N then let
        val () = base_set(b, i, 0.0f)
        val () = val_set(b, i, 0.0f)
        val () = map_set(b, i, 0)
    in
        zero_base(b, i + 1)
    end else
        ()

fn clear_states(b: BIx): void = let
    val () = zero_state(b, 0)
in
    st_set(b, StFlip(), ~1.0f)
end

// Yeni yuvanin kaydi: yasiyor, reset yok, rng yok, durum/ayar sifir, flip -1.
fn init_slot(b: BIx): void = let
    val () = g_alive[b] := 1
    val () = reset_clear(b)
    val () = rng_set(b, RNG_NONE)
    val () = zero_state(b, 0)
    val () = zero_base(b, 0)
in
    st_set(b, StFlip(), ~1.0f)
end

fn f_add(a: float, b: float): float = g0float_add(a, b)

fn f_sub(a: float, b: float): float = g0float_sub(a, b)

fn f_mul(a: float, b: float): float = g0float_mul(a, b)

fn f_div(a: float, b: float): float = g0float_div(a, b)

// --- Dinamik egriler: ham tutamac claim/stash ile tek islemlik kanita cevrilir ---
// Fircanin egrilerini yalniz o firca tutar: g_map'teki tutamac m_new'den gelir, free_mappings'te MAPPING_NONE
// olur ve her claim ayni islemde stash edilir. Bu yuzden MAPPING_NONE olmayan tutamacin claim'i basarisiz
// olamaz; olursa (olu ya da zaten odunc egri) sahiplik degismezi bozulmustur: eski sessiz "etkisiz yazma /
// varsayilan deger" yerine tek bir yerde belirleyici durma.
vtypedef MapLive = [h:nat | h < MAPPING_CAPACITY] (MAP_LIVE(h) | int(h))

fn m_claim(raw: int): MapLive = let
    val (pf | ok, h) = minepaint_mapping_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
    in
        (live | h)
    end else let
        prval None_v() = pf
    in
        anth_die_flat<MapLive>(DieContractViolation())
    end
end

// stash ham tutamaci (h) geri verir; tutamac zaten elde oldugundan sonuc kullanilmaz.
fn m_new{i:nat | i <= MAPPING_INPUTS}(inputs: int(i)): int = let
    val (pf | h) = minepaint_mapping_new(inputs)
in
    minepaint_mapping_stash(pf | h)
end

fn m_free(raw: int): void = let
    val (live | h) = m_claim(raw)
in
    minepaint_mapping_free(live | h)
end

fn m_set_base(raw: int, v: float): void = let
    val (live | h) = m_claim(raw)
    val () = minepaint_mapping_set_base_value(live | h, v)
    (* seen: stash yalniz h'yi geri verir, h zaten elde *)
    val _ = minepaint_mapping_stash(live | h)
in
    ()
end

fn m_set_n(raw: int, input: int, n: int): void = let
    val (live | h) = m_claim(raw)
    val () = minepaint_mapping_set_n(live | h, input, n)
    (* seen: stash yalniz h'yi geri verir, h zaten elde *)
    val _ = minepaint_mapping_stash(live | h)
in
    ()
end

fn m_set_point(raw: int, input: int, index: int, x: float, y: float): void = let
    val (live | h) = m_claim(raw)
    val () = minepaint_mapping_set_point(live | h, input, index, x, y)
    (* seen: stash yalniz h'yi geri verir, h zaten elde *)
    val _ = minepaint_mapping_stash(live | h)
in
    ()
end

fn m_calc(raw: int, data: &(@[float][MAPPING_INPUTS])): float = let
    val (live | h) = m_claim(raw)
    val r = minepaint_mapping_calculate(live | h, data)
    (* seen: stash yalniz h'yi geri verir, h zaten elde *)
    val _ = minepaint_mapping_stash(live | h)
in
    r
end

fn clear_mapping_curves(m: int): void = let
    fun loop{j:nat | j <= MAPPING_INPUTS} .<MAPPING_INPUTS-j>. (j: int(j)): void =
        if j < MAPPING_INPUTS then let
            val () = m_set_n(m, j, 0)
        in
            loop(j + 1)
        end else
            ()
in
    loop(0)
end

// --- Ayar sifirlama ---

// Sifirlamada renk ayarlarinin (34..36) korunup korunmayacagi: eski `keep_color: int` bayragi yerine kapsamli tip.
datatype ColorPolicy =
    | KeepColor
    | ResetColor

fn is_color_setting(i: SettingIx): bool = (i = 34) || (i = 35) || (i = 36)

fn setting_resets(p: ColorPolicy, i: SettingIx): bool =
    case+ p of
    | KeepColor() => not(is_color_setting(i))
    | ResetColor() => true

fn reset_setting_default(b: BIx, i: SettingIx): void = let
    val d = minepaint_brush_setting_def(i)
    val m = map_get(b, i)
    val () = base_set(b, i, d)
    val () = val_set(b, i, d)
in
    if m != MAPPING_NONE then (m_set_base(m, d); clear_mapping_curves(m))
end

fn reset_settings(b: BIx, p: ColorPolicy): void = let
    fun loop{i:nat | i <= MINEPAINT_BRUSH_SETTINGS_COUNT} .<MINEPAINT_BRUSH_SETTINGS_COUNT-i>. (
        i: int(i)
    ): void =
        if i < MINEPAINT_BRUSH_SETTINGS_COUNT then let
            val () = if setting_resets(p, i) then reset_setting_default(b, i)
        in
            loop(i + 1)
        end else
            ()
in
    loop(0)
end

fn alloc_mappings(b: BIx): void = let
    fun loop{i:nat | i <= MINEPAINT_BRUSH_SETTINGS_COUNT} .<MINEPAINT_BRUSH_SETTINGS_COUNT-i>. (
        i: int(i)
    ): void =
        if i < MINEPAINT_BRUSH_SETTINGS_COUNT then let
            val () = map_set(b, i, m_new(MAPPING_INPUTS))
        in
            loop(i + 1)
        end else
            ()
in
    loop(0)
end

fn free_mappings(b: BIx): void = let
    fun loop{i:nat | i <= MINEPAINT_BRUSH_SETTINGS_COUNT} .<MINEPAINT_BRUSH_SETTINGS_COUNT-i>. (
        i: int(i)
    ): void =
        if i < MINEPAINT_BRUSH_SETTINGS_COUNT then let
            val m = map_get(b, i)
            val () = if m != MAPPING_NONE then m_free(m)
            val () = map_set(b, i, MAPPING_NONE)
        in
            loop(i + 1)
        end else
            ()
in
    loop(0)
end

// --- Firca yasam dongusu (tipli cekirdek) ---

fn brush_create(): BIx = let
    val b = alloc_brush()
    val () = init_slot(b)
    val () = reset_mark(b)
    val () = alloc_mappings(b)
    val () = reset_settings(b, ResetColor())
in
    b
end

fn brush_destroy(b: BIx): void = let
    val rng = rng_get(b)
    val () = if rng >= 0 then (rng_double_free(rng); rng_set(b, RNG_NONE))
    val () = free_mappings(b)
in
    recycle_brush(b)
end

fn brush_set_base_value(b: BIx, id: SettingId, v: float): void = let
    val ix = setting_ix(id)
    val m = map_get(b, ix)
    val () = base_set(b, ix, v)
    val () = val_set(b, ix, v)
in
    if m != MAPPING_NONE then m_set_base(m, v)
end

// n sozlesmesi (0 <= n <= 64, n != 1) minepaint_mapping_set_n'dedir (anth_require): eski sessiz filtre
// kaldirildi, bozuk katalog tablosu artik gorunur sekilde durur.
fn brush_set_mapping_n(b: BIx, setting: SettingId, input: InputId, n: int): void =
    m_set_n(map_get(b, setting_ix(setting)), input_ix(input), n)

fn brush_set_mapping_point(
    b: BIx,
    setting: SettingId,
    input: InputId,
    index: int,
    x: float,
    y: float
): void = m_set_point(map_get(b, setting_ix(setting)), input_ix(input), index, x, y)

fn apply_startup_base_values(b: BIx): void = let
    val () = reset_settings(b, ResetColor())
    val () = brush_set_base_value(b, SetOpaque(), 1.0f)
    val () = brush_set_base_value(b, SetOpaqueLinearize(), 1.0f)
    val () = brush_set_base_value(b, SetOpaqueMultiply(), 1.0f)
    val () = brush_set_base_value(b, SetRadiusLogarithmic(), 1.2f)
    val () = brush_set_base_value(b, SetHardness(), 0.1f)
    val () = brush_set_base_value(b, SetDabsPerActualRadius(), 5.0f)
    val () = brush_set_base_value(b, SetDabsPerSecond(), 40.0f)
    val () = brush_set_base_value(b, SetSlowTracking(), 3.0f)
    val () = brush_set_base_value(b, SetTrackingNoise(), 0.0f)
    val () = brush_set_base_value(b, SetAntiAliasing(), 1.0f)
    val () = brush_set_base_value(b, SetColorH(), 1.0f)
    val () = brush_set_base_value(b, SetColorS(), 0.0f)
    val () = brush_set_base_value(b, SetColorV(), 0.729f)
in
    brush_set_base_value(b, SetPaintMode(), 0.0f)
end

fn apply_startup_dynamics(b: BIx): void = let
    val () = brush_set_mapping_n(b, SetRadiusLogarithmic(), InPressure(), 4)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 0, 0.0f, ~1.4f)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 1, 0.8f, 0.0f)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 2, 1.0f, 0.35f)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 3, 2.0f, 0.7f)

    val () = brush_set_mapping_n(b, SetOpaqueMultiply(), InPressure(), 4)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 0, 0.0f, ~1.0f)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 1, 0.8f, 0.0f)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 2, 1.0f, 0.0f)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 3, 2.0f, 0.0f)
in
    reset_mark(b)
end

fn brush_apply_startup(b: BIx): void = let
    val () = apply_startup_base_values(b)
in
    apply_startup_dynamics(b)
end

// --- Dab hesabi: saf yardimcilar ---

// Alan kirpmalari. Buradaki girdiler disaridan ayristirilan degerler degil, motorun kendi ara sonuclaridir
// (interpolasyon, egri ciktisi, katalog taban degeri); libmypaint motor tanimi da ayni yerlerde ret yerine
// sinira oturtur, bu yuzden ret yolu yoktur. `x < k` NaN icin yanlistir: NaN degismeden gecer (eski davranis).
(* clamp: tanimca negatif olamayan nicelikler (dab sayisi, hiz buyuklugu, opaklik, sertlik, basinc); negatif deger yalniz yuvarlama ya da egri/katalog ciktisidir, libmypaint ayni yerde 0'a ceker *)
fn nonneg_f(x: float): float = if x < 0.0f then 0.0f else x

(* clamp: lo pozitif alan siniridir; sonuc logf/bolme/fmodf/pow ussune (log(0), x/0 tanimsiz) ya da tanimca >= 1 olan orana (elips eksen orani, piksel basina dab) girer; libmypaint ayni alt sinirlari kullanir *)
fn floor_f(x: float, lo: float): float = if x < lo then lo else x

// Gercek yaricap libmypaint ACTUAL_RADIUS_MIN/MAX (0.2, 1000) araligindadir: alt sinir dab sayisi bolmesini,
// ust sinir dab basina tile/cizim maliyetini sinirlar.
fn clamp_radius(r_exp: float): float =
    if r_exp < 0.2f then
        0.2f
    else if r_exp > 1000.0f then
        1000.0f
    else
        r_exp

// old -> target ustel izleme adimi: old + (target - old) * fac.
fn follow(old: float, target: float, fac: float): float = f_add(old, f_mul(f_sub(target, old), fac))

// Hareket icin gereken dab sayisi (negatifse 0): mesafe/gercek yaricap, mesafe/temel yaricap ve sure terimleri.
fn dabs_needed(
    dist: float,
    actual_rad: float,
    base_radius: float,
    dt: float,
    rates: @(float, float, float)
): float = let
    val @(dabs_actual, dabs_basic, dabs_sec) = rates
    val res1 = f_mul(f_div(dist, actual_rad), dabs_actual)
    val res2 = f_mul(f_div(dist, base_radius), dabs_basic)
    val res3 = f_mul(dt, dabs_sec)
    val total = f_add(res1, f_add(res2, res3))
in
    nonneg_f(total)
end

fn speed_input(gamma_log: float, speed: float): float = let
    val gamma = expf(gamma_log)
    val c1 = logf(f_add(45.0f, gamma))
    val m = f_mul(0.015f, f_add(45.0f, gamma))
    val q = f_sub(0.5f, f_mul(m, c1))
    val x = nonneg_f(speed)
    val arg = floor_f(f_add(gamma, x), 0.000001f)
in
    f_add(f_mul(logf(arg), m), q)
end

fn viewzoom_input(base_log: float, zoom: float): float = let
    val z = floor_f(zoom, 0.01f)
    val base_r = floor_f(expf(base_log), 0.000001f)
in
    f_sub(base_log, logf(f_div(base_r, z)))
end

fn grid_coord(pos: float, scale: float, axis_scale: float): float = let
    val scaled = floor_f(f_mul(scale, 256.0f), 0.0001f)
    val mag = fabsf(f_mul(pos, axis_scale))
    val wrapped = fmodf(mag, scaled)
    val v = f_mul(f_div(wrapped, scaled), 256.0f)
in
    if pos < 0.0f then f_sub(256.0f, v) else v
end

// Opaklik: negatif 0'a, carpan (> 0 ise) uygulanir, sonuc [0, 1] araligina oturtulur.
fn opaque_clamped(opaque_raw: float, opaque_fac: float): float = let
    val opaque_pos = nonneg_f(opaque_raw)
    val opaque_mult = f_mul(opaque_pos, if opaque_fac > 0.0f then opaque_fac else 1.0f)
in
    if opaque_mult > 1.0f then
        1.0f
    else if opaque_mult < 0.0f then
        0.0f
    else
        opaque_mult
end

// Ust uste binen dablarin toplam opakligi `alpha` olacak sekilde dab basina opaklik (linearize > 0.001).
fn opaque_linearized(alpha: float, linearize: float, sum_dabs: float): float =
    if linearize > 0.001f then let
        val dabs_per_pixel = floor_f(f_mul(sum_dabs, 2.0f), 1.0f)
        val dpp = f_add(1.0f, f_mul(linearize, f_sub(dabs_per_pixel, 1.0f)))
        val beta = f_sub(1.0f, alpha)
        val beta_dab = powf(beta, f_div(1.0f, dpp))
    in
        f_sub(1.0f, beta_dab)
    end else
        alpha

fn compute_anti_aliased_dab(
    radius_raw: float,
    hardness: float,
    min_fadeout: float
): @(float, float) = let
    val current_fadeout = f_mul(radius_raw, f_sub(1.0f, hardness))
in
    if (min_fadeout > 0.0f) * (current_fadeout < min_fadeout) then let
        val opt_rad = f_sub(radius_raw, f_div(f_mul(f_sub(1.0f, hardness), radius_raw), 2.0f))
        val half_min = f_div(min_fadeout, 2.0f)
        val h_calc = f_div(f_sub(opt_rad, half_min), f_add(opt_rad, half_min))
        val final_h = nonneg_f(h_calc)
        val final_r = f_div(min_fadeout, f_sub(1.0f, final_h))
    in
        @(final_r, final_h)
    end else
        @(radius_raw, hardness)
end

fn unit_clamp(x: float): float =
    if x < 0.0f then
        0.0f
    else if x > 1.0f then
        1.0f
    else
        x

// Bir dab adiminin payi: @(step_ddab, frac). Kismi dab varsa adim onu tamamlar.
fn step_fraction(dabs_moved: float, dabs_todo: float): @(float, float) = let
    val step_ddab = if dabs_moved > 0.0f then f_sub(1.0f, dabs_moved) else 1.0f
    val frac = if dabs_todo > 0.00001f then f_div(step_ddab, dabs_todo) else 1.0f
in
    @(step_ddab, frac)
end

// --- Firca durumunu okuyan/yazan adimlar ---

// Gercek yaricap henuz kurulmamissa (<= 0.001) temel yaricapla baslatir ve dondurur.
fn ensure_actual_radius(b: BIx, base_radius: float): float = let
    val cur_rad = st_get(b, StActualRadius())
in
    if cur_rad <= 0.001f then let
        val () = st_set(b, StActualRadius(), base_radius)
    in
        base_radius
    end else
        cur_rad
end

fn calc_dab_rates(b: BIx): @(float, float, float) = let
    val dabs_act_st = st_get(b, StDabsPerActualRadius())
    val dabs_bas_st = st_get(b, StDabsPerBasicRadius())
    val dabs_sec_st = st_get(b, StDabsPerSecond())
    val is_zero = (dabs_act_st = 0.0f) * (dabs_bas_st = 0.0f) * (dabs_sec_st = 0.0f)
in
    if is_zero then
        @(val_of(b, SetDabsPerActualRadius()), val_of(b, SetDabsPerBasicRadius()), val_of(b, SetDabsPerSecond()))
    else
        @(dabs_act_st, dabs_bas_st, dabs_sec_st)
end

fn count_dabs_to(b: BIx, x: float, y: float, dt: float): float = let
    val base_radius = clamp_radius(expf(base_of(b, SetRadiusLogarithmic())))
    val actual_rad = ensure_actual_radius(b, base_radius)
    val dx = f_sub(x, st_get(b, StX()))
    val dy = f_sub(y, st_get(b, StY()))
in
    dabs_needed(hypotf(dx, dy), actual_rad, base_radius, dt, calc_dab_rates(b))
end

// Fircanin rastgele ureteci: ilk kullanimda olusturulur (tohum 1). Yuva degeri RngSlot oldugundan
// `p >= 0` dali tipli rng tutamacidir; yeniden ayristirma yok.
fn jitter_rng(b: BIx): RngH = let
    val p = rng_get(b)
in
    if p >= 0 then
        p
    else let
        val n = rng_double_new(1L)
        val () = rng_set(b, n)
    in
        n
    end
end

fn in_set(arr: &(@[float][MAPPING_INPUTS]), id: InputId, v: float): void = let
    val j = input_ix(id)
in
    arr[j] := v
end

fn populate_input_buffer(
    b: BIx,
    in_p: &(@[float][MAPPING_INPUTS]),
    cur_p: float,
    viewzoom: float,
    base_radius_log: float
): void = let
    val gain = expf(base_of(b, SetPressureGainLog()))
    val gscale = expf(val_of(b, SetGridmapScale()))
    val () = in_set(in_p, InPressure(), f_mul(cur_p, gain))
    val () = in_set(in_p, InRandom(), g0float2float_double_float(rng_double_next(jitter_rng(b))))
    val () = in_set(in_p, InStroke(), st_get(b, StStroke()))
    val () = in_set(
        in_p,
        InSpeed1(),
        speed_input(base_of(b, SetSpeed1Gamma()), st_get(b, StNormSpeed1Slow()))
    )
    val () = in_set(
        in_p,
        InSpeed2(),
        speed_input(base_of(b, SetSpeed2Gamma()), st_get(b, StNormSpeed2Slow()))
    )
    val () = in_set(
        in_p,
        InGridmapX(),
        grid_coord(st_get(b, StActualX()), gscale, val_of(b, SetGridmapScaleX()))
    )
    val () = in_set(
        in_p,
        InGridmapY(),
        grid_coord(st_get(b, StActualY()), gscale, val_of(b, SetGridmapScaleY()))
    )
    // viewzoom_input zoom'u kendisi 0.01'e oturtur (eskiden burada da yapilan ayni kirpma idempotentti).
    val () = in_set(in_p, InViewzoom(), viewzoom_input(base_radius_log, viewzoom))
in
    in_set(in_p, InBrushRadius(), base_radius_log)
end

fun eval_mapping_slot
    {i:nat | i <= MINEPAINT_BRUSH_SETTINGS_COUNT}
    .<MINEPAINT_BRUSH_SETTINGS_COUNT-i>.
(b: BIx, in_p: &(@[float][MAPPING_INPUTS]), i: int(i)): void =
    if i < MINEPAINT_BRUSH_SETTINGS_COUNT then let
        val m = map_get(b, i)
        val v =
            if m != MAPPING_NONE then
                m_calc(m, in_p)
            else
                base_get(b, i)
        val () = val_set(b, i, v)
    in
        eval_mapping_slot(b, in_p, i + 1)
    end else
        ()

fn eval_mappings(b: BIx, in_p: &(@[float][MAPPING_INPUTS])): void = eval_mapping_slot(b, in_p, 0)

// Gercek konum hedef konumu dab basina yavaslatilmis olarak izler.
fn track_actual_position(b: BIx, cur_x: float, cur_y: float, step_ddab: float): void = let
    val fac = f_sub(1.0f, engine_exp_decay(val_of(b, SetSlowTrackingPerDab()), step_ddab))
    val old_act_x = st_get(b, StActualX())
    val old_act_y = st_get(b, StActualY())
    val () = st_set(b, StActualX(), follow(old_act_x, cur_x, fac))
in
    st_set(b, StActualY(), follow(old_act_y, cur_y, fac))
end

// Yavaslatilmis hiz durumu (StNormSpeed1Slow/2Slow) anlik hizi zaman sabitine gore izler.
fn track_speed(b: BIx, st: BrushState, slowness: SettingId, norm_speed: float, dt: float): void = let
    val fac = f_sub(1.0f, engine_exp_decay(val_of(b, slowness), dt))
in
    st_set(b, st, follow(st_get(b, st), norm_speed, fac))
end

fn update_actual_geometry(b: BIx): void = let
    val () = st_set(b, StActualRadius(), clamp_radius(expf(val_of(b, SetRadiusLogarithmic()))))
    val () = st_set(b, StActualEllipticalDabRatio(), val_of(b, SetEllipticalDabRatio()))
in
    st_set(b, StActualEllipticalDabAngle(), val_of(b, SetEllipticalDabAngle()))
end

fn advance_pose(
    b: BIx,
    step_dx: float,
    step_dy: float,
    step_dpress: float,
    viewzoom: float
): @(float, float, float) = let
    val cur_x = f_add(st_get(b, StX()), step_dx)
    val cur_y = f_add(st_get(b, StY()), step_dy)
    val cur_p = nonneg_f(f_add(st_get(b, StPressure()), step_dpress))
    val () = st_set(b, StX(), cur_x)
    val () = st_set(b, StY(), cur_y)
    val () = st_set(b, StPressure(), cur_p)
    val () = st_set(b, StViewzoom(), viewzoom)
in
    @(cur_x, cur_y, cur_p)
end

fn eval_step_inputs(b: BIx, cur_p: float, viewzoom: float): void = let
    val base_radius_log = base_of(b, SetRadiusLogarithmic())
    var inbuf = @[float][MAPPING_INPUTS] (0.0f)
    val () = populate_input_buffer(b, inbuf, cur_p, viewzoom, base_radius_log)
in
    eval_mappings(b, inbuf)
end

// Dab oranlarini durum alanlarina kopyalar; kaynak: hesaplanmis degerler (mirror) ya da taban degerler (seed).
fn mirror_dab_rates(b: BIx): void = let
    val () = st_set(b, StDabsPerBasicRadius(), val_of(b, SetDabsPerBasicRadius()))
    val () = st_set(b, StDabsPerActualRadius(), val_of(b, SetDabsPerActualRadius()))
in
    st_set(b, StDabsPerSecond(), val_of(b, SetDabsPerSecond()))
end

fn seed_dab_rates(b: BIx): void = let
    val () = st_set(b, StDabsPerBasicRadius(), base_of(b, SetDabsPerBasicRadius()))
    val () = st_set(b, StDabsPerActualRadius(), base_of(b, SetDabsPerActualRadius()))
in
    st_set(b, StDabsPerSecond(), base_of(b, SetDabsPerSecond()))
end

fn update_states(
    b: BIx,
    step_ddab: float,
    step_dx: float,
    step_dy: float,
    step_dpress: float,
    step_dtime: float,
    viewzoom: float
): void = let
    val dt = if step_dtime <= 0.0f then 0.001f else step_dtime
    val @(cur_x, cur_y, cur_p) = advance_pose(b, step_dx, step_dy, step_dpress, viewzoom)
    val norm_speed =
        hypotf(f_mul(f_div(step_dx, dt), viewzoom), f_mul(f_div(step_dy, dt), viewzoom))
    val () = eval_step_inputs(b, cur_p, viewzoom)
    val () = mirror_dab_rates(b)
    val () = track_actual_position(b, cur_x, cur_y, step_ddab)
    val () = track_speed(b, StNormSpeed1Slow(), SetSpeed1Slowness(), norm_speed, dt)
    val () = track_speed(b, StNormSpeed2Slow(), SetSpeed2Slowness(), norm_speed, dt)
in
    update_actual_geometry(b)
end

fn compute_opaque_final(b: BIx): float = let
    val alpha = opaque_clamped(val_of(b, SetOpaque()), val_of(b, SetOpaqueMultiply()))
    val sum_dabs = f_add(st_get(b, StDabsPerActualRadius()), st_get(b, StDabsPerBasicRadius()))
in
    opaque_linearized(alpha, base_of(b, SetOpaqueLinearize()), sum_dabs)
end

fn dab_jitter(b: BIx): @(float, float) = let
    val jitter = val_of(b, SetOffsetByRandom())
    val amp = if g0float_gt(jitter, 0.0f) then jitter else 0.0f
    val spread = f_mul(amp, expf(base_of(b, SetRadiusLogarithmic())))
in
    if g0float_gt(amp, 0.0f) then let
        val jx = f_mul(rand_gauss(jitter_rng(b)), spread)
        val jy = f_mul(rand_gauss(jitter_rng(b)), spread)
    in
        @(jx, jy)
    end else
        @(0.0f, 0.0f)
end

fn dab_color(b: BIx): @(float, float, float) =
    engine_hsv_to_rgb(base_of(b, SetColorH()), base_of(b, SetColorS()), base_of(b, SetColorV()))

fn dab_shape(b: BIx): @(float, float) =
    compute_anti_aliased_dab(
        st_get(b, StActualRadius()),
        unit_clamp(val_of(b, SetHardness())),
        val_of(b, SetAntiAliasing())
    )

fn draw_dab(gio: !GL_IO | b: BIx, tgt: MpTarget): void = let
    val opaque_final = compute_opaque_final(b)
    val @(jx, jy) = dab_jitter(b)
    val x = f_add(st_get(b, StActualX()), jx)
    val y = f_add(st_get(b, StActualY()), jy)
    val @(color_r, color_g, color_b) = dab_color(b)
    val @(final_radius, final_hardness) = dab_shape(b)
    val aspect = floor_f(st_get(b, StActualEllipticalDabRatio()), 1.0f)
    val angle = st_get(b, StActualEllipticalDabAngle())
    (* seen: 1 = dab islendi, 0 = yuzey dab'i reddetti (NaN / tile araligi disi koordinat; canvas/gl_surface.dats).
       libmypaint'te oldugu gibi firca durumu cizim sonucundan bagimsiz ilerler, bu yuzden bayrak kullanilmaz *)
    val _ = draw_dab_on(
        gio | tgt,
        x,
        y,
        final_radius,
        color_r,
        color_g,
        color_b,
        opaque_final,
        final_hardness,
        aspect,
        angle
    )
in
    ()
end

// Vurusu yeniden baslatir: konum/basinc hedefe oturur, yaricap ve dab oranlari taban degerlerden kurulur.
fn restart_stroke(b: BIx, x: float, y: float, p_clean: float): void = let
    val () = reset_clear(b)
    val () = clear_states(b)
    val () = st_set(b, StX(), x)
    val () = st_set(b, StY(), y)
    val () = st_set(b, StActualX(), x)
    val () = st_set(b, StActualY(), y)
    val () = st_set(b, StPressure(), p_clean)
    val () = st_set(b, StStroke(), 1.0f)
    val () = st_set(b, StActualRadius(), clamp_radius(expf(base_of(b, SetRadiusLogarithmic()))))
in
    seed_dab_rates(b)
end

fn step_deltas(
    b: BIx,
    frac: float,
    target_x: float,
    target_y: float,
    p_clean: float
): @(float, float, float) =
    @(
        f_mul(frac, f_sub(target_x, st_get(b, StX()))),
        f_mul(frac, f_sub(target_y, st_get(b, StY()))),
        f_mul(frac, f_sub(p_clean, st_get(b, StPressure())))
    )

// Bir dab adimi: durumlari ilerletir, dab cizer; kalan sure ve sonraki dab sayisini dondurur.
fn dab_step(
    gio: !GL_IO | b: BIx,
    tgt: MpTarget,
    target_x: float,
    target_y: float,
    p_clean: float,
    dtime_left: double,
    dabs_moved: float,
    dabs_todo: float,
    viewzoom: float
): @(double, float) = let
    val @(step_ddab, frac) = step_fraction(dabs_moved, dabs_todo)
    val @(step_dx, step_dy, step_dpress) = step_deltas(b, frac, target_x, target_y, p_clean)
    val step_dt_float = f_mul(frac, g0float2float_double_float(dtime_left))
    val () = update_states(b, step_ddab, step_dx, step_dy, step_dpress, step_dt_float, viewzoom)
    val () = st_set(b, StFlip(), f_mul(st_get(b, StFlip()), ~1.0f))
    val () = draw_dab(gio | b, tgt)
    val rem_dt = dtime_left - g0float2float_float_double(step_dt_float)
in
    @(rem_dt, count_dabs_to(b, target_x, target_y, g0float2float_double_float(rem_dt)))
end

fun dab_loop{k:nat} .<k>. (
    gio: !GL_IO | k: int(k),
    b: BIx,
    tgt: MpTarget,
    target_x: float,
    target_y: float,
    p_clean: float,
    dtime_left: double,
    dabs_moved: float,
    dabs_todo: float,
    viewzoom: float
): @(double, float, float) =
    if k > 0 then
        if f_add(dabs_moved, dabs_todo) >= 1.0f then let
            val @(rem_dt, next_todo) = dab_step(
                gio | b,
                tgt,
                target_x,
                target_y,
                p_clean,
                dtime_left,
                dabs_moved,
                dabs_todo,
                viewzoom
            )
        in
            dab_loop(
                gio | k - 1,
                b,
                tgt,
                target_x,
                target_y,
                p_clean,
                rem_dt,
                0.0f,
                next_todo,
                viewzoom
            )
        end else
            @(dtime_left, dabs_moved, dabs_todo)
    else
        anth_die_flat<@(double, float, float)>(DieFuelDab())

fn smoothed_target(b: BIx, x: float, y: float, dt_float: float): @(float, float) = let
    val fac = f_sub(1.0f, engine_exp_decay(val_of(b, SetSlowTracking()), f_mul(100.0f, dt_float)))
in
    @(follow(st_get(b, StX()), x, fac), follow(st_get(b, StY()), y, fac))
end

// Hareketin kalan kismini isler: kalan dab/sure durumlarini yazar.
fn finish_motion(
    b: BIx,
    target_x: float,
    target_y: float,
    p_clean: float,
    viewzoom: float,
    rem_dt: double,
    rem_moved: float,
    rem_todo: float
): void = let
    val end_dx = f_sub(target_x, st_get(b, StX()))
    val end_dy = f_sub(target_y, st_get(b, StY()))
    val end_dpress = f_sub(p_clean, st_get(b, StPressure()))
    val () = update_states(
        b,
        rem_todo,
        end_dx,
        end_dy,
        end_dpress,
        g0float2float_double_float(rem_dt),
        viewzoom
    )
in
    st_set(b, StPartialDabs(), f_add(rem_moved, rem_todo))
end

fn run_motion(
    gio: !GL_IO | b: BIx,
    tgt: MpTarget,
    x: float,
    y: float,
    p_clean: float,
    dt_clean: double,
    viewzoom: float
): void = let
    val @(target_x, target_y) = smoothed_target(b, x, y, g0float2float_double_float(dt_clean))
    val init_todo = count_dabs_to(b, target_x, target_y, g0float2float_double_float(dt_clean))
    val init_moved = st_get(b, StPartialDabs())
    // Olcu yok: dab sayisi float durumuna (dabs_moved + dabs_todo >= 1) bagli; hareket basina ust sinir.
    val @(rem_dt, rem_moved, rem_todo) = dab_loop(
        gio | FUEL_DABS_PER_MOTION,
        b,
        tgt,
        target_x,
        target_y,
        p_clean,
        dt_clean,
        init_moved,
        init_todo,
        viewzoom
    )
in
    finish_motion(b, target_x, target_y, p_clean, viewzoom, rem_dt, rem_moved, rem_todo)
end

// Vurus olayinin turu: yeniden baslatma (uzun ara > 5 sn ya da bekleyen reset) ya da hareket.
datatype StrokeKind =
    | StrokeRestart
    | StrokeMotion

fn stroke_kind(b: BIx, dtime: double): StrokeKind =
    if (dtime > 5.0) || reset_pending(b) then StrokeRestart() else StrokeMotion()

// --- Tipli (BRUSH_LIVE kanitli) cekirdek giris noktalari: bildirimleri brush_internal.sats'ta, draw_engine.dats
// sarmalar ---

implement brush_live_reset(b) = reset_mark(b)

implement brush_live_set_base_value(b, id, v) = brush_set_base_value(b, id, v)

implement brush_live_get_base_value(b, id) = base_of(b, id)

implement brush_live_apply_startup(b) = brush_apply_startup(b)

implement brush_live_stroke(gio | b, tgt, x, y, pressure, dtime, viewzoom) = let
    val p_clean = nonneg_f(pressure)
in
    case+ stroke_kind(b, dtime) of
    | StrokeRestart() => (restart_stroke(b, x, y, p_clean); 1)
    | StrokeMotion() => let
        val dt_clean = if dtime <= 0.0 then 0.0001 else dtime
        val () = run_motion(gio | b, tgt, x, y, p_clean, dt_clean, viewzoom)
    in
        0
    end
end

// --- Katalog yukleme yuzu (brush_load.sats): BRUSH_LIVE kaniti yasayan fircayi tasir, ayristirma yok ---

implement draw_engine_brush_set_base_value(pf | b, id, v) = brush_set_base_value(b, id, v)

implement draw_engine_brush_set_mapping_n(pf | b, setting, input, n) = brush_set_mapping_n(b, setting, input, n)

implement draw_engine_brush_set_mapping_point(pf | b, setting, input, index, x, y) =
    brush_set_mapping_point(b, setting, input, index, x, y)

implement draw_engine_brush_prepare_load(pf | b) = (reset_settings(b, KeepColor()); reset_mark(b))

// --- Kanitsiz ham int C yuzu (brush_internal.sats): tutamac burada BIR kez ayristirilir, ret tipli doner ---

// Odunc alinmis (claim edilmis) firca serbest birakilmaz: BRUSH_LIVE kaniti yasayan fircayi iddia eder.
implement draw_engine_brush_free(raw) = let
    val @(ok, b) = live_brush(raw)
    val freeable = ok * not(brush_claimed(b))
    val () = if freeable then brush_destroy(b)
in
    freeable
end

implement draw_engine_brush_get_state(raw, id) = let
    val @(ok, b) = live_brush(raw)
in
    if ok then @(true, st_get(b, id)) else @(false, 0.0f)
end

implement draw_engine_brush_set_state(raw, id, v) = let
    val @(ok, b) = live_brush(raw)
    val () = if ok then st_set(b, id, v)
in
    ok
end

// --- Yetenek kaniti: sahip ham tutamaci stash/claim ile birakir/geri alir (sys/capability.sats aksiyomlari;
// yalniz minepaint_brush_new ve minepaint_brush_claim uretir). ---
implement minepaint_brush_stash(pf | b) = let
    prval () = cap_burn(pf)
    val () = g_claim[b] := 0
in
    b
end

fn claim_live_brush(
    b: BIx
): [ok:bool][b2:nat | b2 < BRUSH_CAP] (option_v(BRUSH_LIVE(b2), ok) | bool(ok), int(b2)) =
    // Cift claim engeli: firca zaten odunc alinmissa kanit bir daha uretilmez.
    if (g_alive[b] != 0) * not(brush_claimed(b)) then let
        val () = g_claim[b] := 1
    in
        (Some_v(cap_mint()) | true, b)
    end else
        (None_v() | false, b)

implement minepaint_brush_claim(raw) = let
    val @(ok, b) = ix_try(raw, BRUSH_CAP)
in
    if ok then
        claim_live_brush(b)
    else
        (None_v() | false, b)
end

implement minepaint_brush_new() = let
    val b = brush_create()
in
    (cap_mint() | b)
end
