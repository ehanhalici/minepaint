// src/draw_engine/brush.dats
// Brush records live in a linear arena (BrushArena, owned by the canvas arena; freed at shutdown).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/narrow.hats"
#include "sys/bounded_int.hats"
#include "./minepaint_types.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "draw_engine/brush_view.sats"

staload "draw_engine/setting_id.sats"
staload "draw_engine/state_id.sats"
staload "draw_engine/input_id.sats"
staload "draw_engine/helpers.sats"
staload "sys/fmath.sats"
staload "sys/nzfloat.sats"
staload "draw_engine/rng.sats"
staload "draw_engine/brush_settings.sats"
staload "draw_engine/brush_load.sats"
staload "draw_engine/mapping_view.sats"
staload "draw_engine/brush_internal.sats"
#include "./brushsettings_gen.hats"

#define ST_N 44
#define BV_N MINEPAINT_BRUSH_SETTINGS_COUNT
#define ST_SLOTS (BRUSH_CAP * ST_N)
#define BV_SLOTS (BRUSH_CAP * BV_N)

// Arena kapasitelerinin iliskisi DERLEME ZAMANI olgusudur: firca yuvasi b'nin ayari i'nin egrisi egri arenasinin
// bv_slot(b, i) yuvasidir (map_slot), ureteci rng arenasinin b yuvasidir (rng_of). Yuva aramasi ve "arena dolu" dali
// yoktur; map_slot/rng_of'un tipi her cagri yerinde BRUSH_CAP * BV_N <= MAPPING_CAPACITY ve BRUSH_CAP <= RNG_CAP'i
// cozucuye kanitlatir. Esitsizliklerden biri bozulursa bu tanim (ve map_slot/rng_of) `unsolved constraint` ile
// derlenmez.
prfn brush_arenas_fit(): [BRUSH_CAP * BV_N <= MAPPING_CAPACITY; BRUSH_CAP <= RNG_CAP] void = ()

// Arenalar dogrusal BrushRec kaydindadir (`bs: &BrushRec(n)` son parametre). Icerideki tum islevler BIx + tipli
// ayar/durum indeksi (SettingIx / state_ix) alir ve yeniden denetlemez. Disa acik her islem {b,n | b < n} tutamac ve
// BrushArena(n) alir; kutu n <= BRUSH_CAP'i tasidigi icin b < BRUSH_CAP (BIx) cozucuye kanitlidir. Yasama denetimi
// ve claim/stash bayragi yoktur: firca yok edilmez, yuvalar sirayla verilir (yuva b yasiyor <=> b < n).
typedef BIx = Ix(BRUSH_CAP)

// Firca tutamacinin temsili (draw_engine/brush_view.sats): statik indeksi tasiyan int. Yalniz bu dosyada acik.
// DEGISMEZ: BrushId(b) degeri b'dir ve yalniz minepaint_brush_new (b = o anki firca sayisi) ve brush_first (0) uretir.
// INDIRGENEMEZ: gecerlilik (b < n, BrushArena(n)) statik indekstedir ve tutamac duz bir int(b) olsa da gecerli olurdu; assume'un
// korudugu sey KOKENDIR: tutamac tamsayidan ya da kayittan uydurulamaz, baska turdeki tutamac yerine verilemez,
// uzerinde tamsayi islemi yapilamaz (tests/negative/handle_*). Saydam bir tip (int, kayit sarmalayici, fantom indeks)
// her ice alana kurucuyu acardi; ATS'te kurucusu gizli tip yalniz abstype + assume ile kurulur.
assume BrushId(b:int) = int(b)

// Firca arenasi (G25: surec omurlu global yok): dogrusal kayit, egri (MapArena) ve rng (RngArena) arenalarinin da
// sahibidir. Kutu (BrushBox(n)) BrushArena(n)'nin (brush_view.sats) temsilidir; disarida soyuttur. Kutunun ilk
// alani n = olusturulmus firca sayisi = sonraki yuva (tipte, kutu n <= BRUSH_CAP tasir).
// Gercek yaricap durumu (libmypaint STATE_ACTUAL_RADIUS) ham float durum dizisinde DEGIL, tipli yuvadadir:
// @(kuruldu_mu, yaricap). Tek yazari radius_store'dur ve yalniz clamp_radius ciktisini (NzF(1)) alir; kurulmamis
// yuva (yeni firca) eski 0.0 degerinin karsiligidir (eski `<= 0.001` sinamasi yalniz onu yakaliyordu, cunku
// clamp_radius >= 0.2 ya da NaN yazar). StN4 (eski StActualRadius) ham durum dizisinde kullanilmaz.
typedef RadiusSlot = @(bool, PosF)

// Kurulmamis yaricap yuvasi (yeni firca; eski 0.0). Yaricap bileseni okunmaz (radius_store ilk okumadan once yazar).
fn radius_unset():<> RadiusSlot = @(false, posf_lit(FL_1()))

vtypedef BrushRec = @{
    g_reset = arrayptr(int, BRUSH_CAP),
    g_radius = arrayptr(RadiusSlot, BRUSH_CAP),
    g_state = arrayptr(float, ST_SLOTS),
    g_base = arrayptr(float, BV_SLOTS),
    g_val = arrayptr(float, BV_SLOTS),
    g_maps = MapArena,
    g_rngs = RngArena
}

datavtype BrushBox(int) =
    | {n:nat | n <= BRUSH_CAP} BRUSH_BOX(n) of (int(n), BrushRec)

// BrushArena(n) = BrushBox(n): n olusturulmus firca, 0 <= n <= BRUSH_CAP; yuva b (b < n) brush_create ile kurulmustur.
// DEGISMEZ: yuva b < n'nin durum/ayar/egri/rng kayitlari brush_create ile kurulmustur; egri arenasi ve rng arenasi bu
// fircalarindir. INDIRGENEMEZ: saydam bir datavtype kurucusunu (BRUSH_BOX) acardi; sayac ve diziler disarida
// uretilebilir oldugundan BrushArena(n) kurulmamis yuvalarla uydurulabilirdi (tests/negative/arena_count_forge.dats
// yalniz brush_arena_new yolunu sinar). Kurucusu gizli tip ATS'te yalniz abstype + assume ile kurulur.
assume BrushArena(n:int) = BrushBox(n)

implement brush_arena_new() =
    BRUSH_BOX(
        0,
        @{
            g_reset = arrayptr_make_elt<int>(i2sz(BRUSH_CAP), 0),
            g_radius = arrayptr_make_elt<RadiusSlot>(i2sz(BRUSH_CAP), radius_unset()),
            g_state = arrayptr_make_elt<float>(i2sz(ST_SLOTS), 0.0f),
            g_base = arrayptr_make_elt<float>(i2sz(BV_SLOTS), 0.0f),
            g_val = arrayptr_make_elt<float>(i2sz(BV_SLOTS), 0.0f),
            g_maps = mapping_arena_new(),
            g_rngs = rng_arena_new()
        }
    )

// Kapanis: fircalar yasiyor olsa da (uygulama cikarken) arenalar oldugu gibi birakilir; tutamaclar artik
// kullanilamaz cunku arena dogrusal olarak tuketildi.
implement brush_arena_free(ba) = let
    val+ ~BRUSH_BOX(_, bs) = ba
    val () = arrayptr_free(bs.g_reset)
    val () = arrayptr_free(bs.g_radius)
    val () = arrayptr_free(bs.g_state)
    val () = arrayptr_free(bs.g_base)
    val () = arrayptr_free(bs.g_val)
    val () = mapping_arena_free(bs.g_maps)
in
    rng_arena_free(bs.g_rngs)
end

fn st_slot{h:nat | h < BRUSH_CAP}{i:nat | i < ST_N}(
    h: int(h),
    i: int(i)
):<> [s:nat | s < ST_SLOTS] int(s) = h * ST_N + i

fn bv_slot{h:nat | h < BRUSH_CAP}{i:nat | i < BV_N}(
    h: int(h),
    i: int(i)
):<> [s:nat | s < BV_SLOTS] int(s) = h * BV_N + i

// Fircanin ayar egrisi: egri arenasinda sabit yuva (MapIx tipi BV_SLOTS <= MAPPING_CAPACITY'yi kanitlatir).
fn map_slot(b: BIx, i: SettingIx):<> MapIx = bv_slot(b, i)

// Fircanin ureteci: rng arenasinda ayni indeksli yuva (RngH tipi BRUSH_CAP <= RNG_CAP'i kanitlatir).
fn rng_of(b: BIx):<> RngH = b

// --- Tipli erisimciler (indeksler derleme zamaninda sinirli; calisma zamani denetimi yok) ---

fn st_get(b: BIx, id: BrushState, bs: &BrushRec):<> float =
    arrayptr_get_at(bs.g_state, st_slot(b, state_ix(id)))

fn st_set(b: BIx, id: BrushState, v: float, bs: &BrushRec):<!wrt> void =
    arrayptr_set_at(bs.g_state, st_slot(b, state_ix(id)), v)

fn base_get(b: BIx, i: SettingIx, bs: &BrushRec):<> float =
    arrayptr_get_at(bs.g_base, bv_slot(b, i))

fn base_set(b: BIx, i: SettingIx, v: float, bs: &BrushRec):<!wrt> void =
    arrayptr_set_at(bs.g_base, bv_slot(b, i), v)

fn val_get(b: BIx, i: SettingIx, bs: &BrushRec):<> float = arrayptr_get_at(bs.g_val, bv_slot(b, i))

fn val_set(b: BIx, i: SettingIx, v: float, bs: &BrushRec):<!wrt> void =
    arrayptr_set_at(bs.g_val, bv_slot(b, i), v)

fn base_of(b: BIx, id: SettingId, bs: &BrushRec):<> float = base_get(b, setting_ix(id), bs)

fn val_of(b: BIx, id: SettingId, bs: &BrushRec):<> float = val_get(b, setting_ix(id), bs)

fn reset_pending(b: BIx, bs: &BrushRec):<> bool = arrayptr_get_at(bs.g_reset, b) != 0

fn reset_mark(b: BIx, bs: &BrushRec):<!wrt> void = arrayptr_set_at(bs.g_reset, b, 1)

fn reset_clear(b: BIx, bs: &BrushRec):<!wrt> void = arrayptr_set_at(bs.g_reset, b, 0)

// Gercek yaricapin tek yazari: deger tipte pozitiftir (clamp_radius / temel yaricap, NzF(1)).
fn radius_store(b: BIx, r: PosF, bs: &BrushRec):<!wrt> void =
    arrayptr_set_at(bs.g_radius, b, @(true, r))

fn radius_slot(b: BIx, bs: &BrushRec):<> RadiusSlot = arrayptr_get_at(bs.g_radius, b)

fun zero_state{i:nat | i <= ST_N} .<ST_N-i>. (b: BIx, i: int(i), bs: &BrushRec):<!wrt> void =
    if i < ST_N then let
        val () = arrayptr_set_at(bs.g_state, st_slot(b, i), 0.0f)
    in
        zero_state(b, i + 1, bs)
    end else
        ()

fun zero_base{i:nat | i <= BV_N} .<BV_N-i>. (b: BIx, i: int(i), bs: &BrushRec):<!wrt> void =
    if i < BV_N then let
        val () = base_set(b, i, 0.0f, bs)
        val () = val_set(b, i, 0.0f, bs)
    in
        zero_base(b, i + 1, bs)
    end else
        ()

fn clear_states(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = zero_state(b, 0, bs)
in
    st_set(b, StFlip(), ~1.0f, bs)
end

// Yeni yuvanin kaydi: reset yok, rng olu (ilk okumada tohumlanir), durum/ayar sifir, flip -1.
fn init_slot(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = reset_clear(b, bs)
    val () = arrayptr_set_at(bs.g_radius, b, radius_unset())
    val () = rng_double_free(rng_of(b), bs.g_rngs)
    val () = zero_state(b, 0, bs)
    val () = zero_base(b, 0, bs)
in
    st_set(b, StFlip(), ~1.0f, bs)
end

fn f_add(a: float, b: float):<> float = g0float_add(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul(a, b)

// --- Dinamik egriler: fircanin her ayarinin egrisi egri arenasinda sabit yuvadadir (map_slot) ---

fn m_set_base(b: BIx, i: SettingIx, v: float, bs: &BrushRec):<!wrt> void =
    minepaint_mapping_set_base_value(map_slot(b, i), v, bs.g_maps)

fn clear_mapping_curves(b: BIx, i: SettingIx, bs: &BrushRec):<!wrt> void = let
    fun loop{j:nat | j <= MAPPING_INPUTS} .<MAPPING_INPUTS-j>. (
        j: int(j),
        bs: &BrushRec
    ):<!wrt> void =
        if j < MAPPING_INPUTS then let
            val () = minepaint_mapping_set_n(map_slot(b, i), j, 0, bs.g_maps)
        in
            loop(j + 1, bs)
        end else
            ()
in
    loop(0, bs)
end

// --- Ayar sifirlama ---

// Sifirlamada renk ayarlarinin (34..36) korunup korunmayacagi: eski `keep_color: int` bayragi yerine kapsamli tip.
datatype ColorPolicy =
    | KeepColor
    | ResetColor

fn is_color_setting(i: SettingIx):<> bool = (i = 34) || (i = 35) || (i = 36)

fn setting_resets(p: ColorPolicy, i: SettingIx):<> bool =
    case+ p of
    | KeepColor() => not(is_color_setting(i))
    | ResetColor() => true

fn reset_setting_default(b: BIx, i: SettingIx, bs: &BrushRec):<!wrt> void = let
    val d = minepaint_brush_setting_def(i)
    val () = base_set(b, i, d, bs)
    val () = val_set(b, i, d, bs)
    val () = m_set_base(b, i, d, bs)
in
    clear_mapping_curves(b, i, bs)
end

fn reset_settings(b: BIx, p: ColorPolicy, bs: &BrushRec):<!wrt> void = let
    fun loop{i:nat | i <= MINEPAINT_BRUSH_SETTINGS_COUNT} .<MINEPAINT_BRUSH_SETTINGS_COUNT-i>. (
        i: int(i),
        bs: &BrushRec
    ):<!wrt> void =
        if i < MINEPAINT_BRUSH_SETTINGS_COUNT then let
            val () = if setting_resets(p, i) then reset_setting_default(b, i, bs)
        in
            loop(i + 1, bs)
        end else
            ()
in
    loop(0, bs)
end

// Fircanin egri yuvalarini yeni egri durumuna getirir (eski m_new: bos yuva + malloc+memset esdegeri).
fn init_mappings(b: BIx, bs: &BrushRec):<!wrt> void = let
    fun loop{i:nat | i <= MINEPAINT_BRUSH_SETTINGS_COUNT} .<MINEPAINT_BRUSH_SETTINGS_COUNT-i>. (
        i: int(i),
        bs: &BrushRec
    ):<!wrt> void =
        if i < MINEPAINT_BRUSH_SETTINGS_COUNT then let
            val () = minepaint_mapping_init(map_slot(b, i), bs.g_maps)
        in
            loop(i + 1, bs)
        end else
            ()
in
    loop(0, bs)
end

// --- Firca yasam dongusu (tipli cekirdek) ---

fn brush_create(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = init_slot(b, bs)
    val () = reset_mark(b, bs)
    val () = init_mappings(b, bs)
in
    reset_settings(b, ResetColor(), bs)
end

fn brush_set_base_value(b: BIx, id: SettingId, v: float, bs: &BrushRec):<!wrt> void = let
    val ix = setting_ix(id)
    val () = base_set(b, ix, v, bs)
    val () = val_set(b, ix, v, bs)
in
    m_set_base(b, ix, v, bs)
end

// n sozlesmesi (0 ya da [2, 64]) tiptedir (CurveN): katalog tablolari ayni tipi saklar, denetim yok.
fn brush_set_mapping_n(
    b: BIx,
    setting: SettingId,
    input: InputId,
    n: CurveN,
    bs: &BrushRec
):<!wrt> void =
    minepaint_mapping_set_n(map_slot(b, setting_ix(setting)), input_ix(input), n, bs.g_maps)

fn brush_set_mapping_point(
    b: BIx,
    setting: SettingId,
    input: InputId,
    index: PointIx,
    x: float,
    y: float,
    bs: &BrushRec
):<!wrt> void =
    minepaint_mapping_set_point(
        map_slot(b, setting_ix(setting)),
        input_ix(input),
        index,
        x,
        y,
        bs.g_maps
    )

fn apply_startup_base_values(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = reset_settings(b, ResetColor(), bs)
    val () = brush_set_base_value(b, SetOpaque(), 1.0f, bs)
    val () = brush_set_base_value(b, SetOpaqueLinearize(), 1.0f, bs)
    val () = brush_set_base_value(b, SetOpaqueMultiply(), 1.0f, bs)
    val () = brush_set_base_value(b, SetRadiusLogarithmic(), 1.2f, bs)
    val () = brush_set_base_value(b, SetHardness(), 0.1f, bs)
    val () = brush_set_base_value(b, SetDabsPerActualRadius(), 5.0f, bs)
    val () = brush_set_base_value(b, SetDabsPerSecond(), 40.0f, bs)
    val () = brush_set_base_value(b, SetSlowTracking(), 3.0f, bs)
    val () = brush_set_base_value(b, SetTrackingNoise(), 0.0f, bs)
    val () = brush_set_base_value(b, SetAntiAliasing(), 1.0f, bs)
    val () = brush_set_base_value(b, SetColorH(), 1.0f, bs)
    val () = brush_set_base_value(b, SetColorS(), 0.0f, bs)
    val () = brush_set_base_value(b, SetColorV(), 0.729f, bs)
in
    brush_set_base_value(b, SetPaintMode(), 0.0f, bs)
end

fn apply_startup_dynamics(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = brush_set_mapping_n(b, SetRadiusLogarithmic(), InPressure(), 4, bs)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 0, 0.0f, ~1.4f, bs)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 1, 0.8f, 0.0f, bs)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 2, 1.0f, 0.35f, bs)
    val () = brush_set_mapping_point(b, SetRadiusLogarithmic(), InPressure(), 3, 2.0f, 0.7f, bs)

    val () = brush_set_mapping_n(b, SetOpaqueMultiply(), InPressure(), 4, bs)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 0, 0.0f, ~1.0f, bs)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 1, 0.8f, 0.0f, bs)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 2, 1.0f, 0.0f, bs)
    val () = brush_set_mapping_point(b, SetOpaqueMultiply(), InPressure(), 3, 2.0f, 0.0f, bs)
in
    reset_mark(b, bs)
end

fn brush_apply_startup(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = apply_startup_base_values(b, bs)
in
    apply_startup_dynamics(b, bs)
end

// --- Dab hesabi: saf yardimcilar ---

// Alan kirpmalari motor TANIMIDIR (libmypaint ayni yerlerde ret yerine sinira oturtur; girdiler disaridan ayristirilan
// degerler degil, motorun kendi ara sonuclaridir: interpolasyon, egri ciktisi, katalog taban degeri) ve hepsi
// sys/nzfloat.sats'in adli tipli kuruculardir: negatif olmayan nicelik nnf_floor0 (NnF), birim aralik unitf_clamp
// (UnitF), pozitif alt sinir posf_floor (NzF(1); logf/bolme argumani), >= 1 orani geone_floor (NzF(2); elips eksen
// orani), yaricap posf_clamp. `x < k` NaN icin yanlistir: NaN degismeden gecer (eski davranis, tiplerin "ya da NaN"i).
fn nonneg_f(x: float):<> float = nzf_val(nnf_floor0(x))

// Gercek yaricap libmypaint ACTUAL_RADIUS_MIN/MAX (0.2, 1000) araligindadir: alt sinir dab sayisi bolmesini,
// ust sinir dab basina tile/cizim maliyetini sinirlar. Kirpma motor tanimidir (libmypaint ayni yerde ret yerine
// sinira oturtur); sonucun pozitifligi TIPTEDIR (NzF(1): sys/nzfloat.sats posf_clamp, ayni iki karsilastirma).
fn clamp_radius(r_exp: float):<> NzF(1) = posf_clamp(r_exp, FL_0_2(), FL_1000())

// old -> target ustel izleme adimi: old + (target - old) * fac.
fn follow(old: float, target: float, fac: float):<> float =
    f_add(old, f_mul(f_sub(target, old), fac))

// Hareket icin gereken dab sayisi (negatifse 0): mesafe/gercek yaricap, mesafe/temel yaricap ve sure terimleri.
fn dabs_needed(
    dist: float,
    actual_rad: PosF,
    base_radius: NzF(1),
    dt: float,
    rates: @(float, float, float)
):<> float = let
    val @(dabs_actual, dabs_basic, dabs_sec) = rates
    val res1 = f_mul(nzf_div(dist, actual_rad), dabs_actual)
    val res2 = f_mul(nzf_div(dist, base_radius), dabs_basic)
    val res3 = f_mul(dt, dabs_sec)
    val total = f_add(res1, f_add(res2, res3))
in
    nonneg_f(total)
end

fn speed_input(gamma_log: float, speed: float):<> float = let
    // gamma = e^gamma_log: nnf_floor0 korumasi NnF kurar (e^x hic negatif degildir, dal tetiklenmez; deger ayni);
    // 45 + gamma > 0 ya da NaN (NzF(1)): fm_logf alaninda.
    val gamma_nn = nnf_floor0(fm_expf(gamma_log))
    val gamma = nzf_val(gamma_nn)
    val g45 = posf_lit_plus(FL_45(), gamma_nn)
    val c1 = fm_logf(g45)
    val m = f_mul(0.015f, nzf_val(g45))
    val q = f_sub(0.5f, f_mul(m, c1))
    val x = nonneg_f(speed)
    val arg = posf_floor(f_add(gamma, x), FL_1e_6())
in
    f_add(f_mul(fm_logf(arg), m), q)
end

fn viewzoom_input(base_log: float, zoom: float):<> float = let
    val z = posf_floor(zoom, FL_0_01())
    val base_r = posf_floor(fm_expf(base_log), FL_1e_6())
in
    // base_r / z: iki pozitif sinifin bolumu >= +0 ya da NaN (NnF; z = +inf ise +0, fm_logf -inf verir).
    f_sub(base_log, fm_logf(posf_ratio(base_r, z)))
end

fn grid_coord(pos: float, scale: float, axis_scale: float):<> float = let
    val scaled = posf_floor(f_mul(scale, 256.0f), FL_1e_4())
    val mag = nnf_abs(f_mul(pos, axis_scale))
    val wrapped = fm_fmodf(mag, scaled)
    val v = f_mul(nzf_div(wrapped, scaled), 256.0f)
in
    if pos < 0.0f then f_sub(256.0f, v) else v
end

// Opaklik (libmypaint ile ayni): negatif 0'a, carpan uygulanir, sonuc [0, 1] araligina oturtulur
// (carpan <= 0 ise opaklik 0: dab gorunmez).
fn opaque_clamped(opaque_raw: float, opaque_fac: float):<> UnitF = let
    val opaque_pos = nonneg_f(opaque_raw)
    val opaque_mult = f_mul(opaque_pos, opaque_fac)
in
    // [0, 1]'e oturtma (eski sira `> 1` sonra `< 0`; bir deger ikisini birden saglamaz, NaN ikisinde de yanlis: ayni sonuc)
    unitf_clamp(opaque_mult)
end

// Ust uste binen dablarin toplam opakligi `alpha` olacak sekilde dab basina opaklik (linearize > 0.001).
// dpp = 1 + linearize * (dabs_per_pixel - 1) >= 1: tipte (geone_affine; linearize > 0.001 korumasi, dabs_per_pixel
// >= 1 kirpmasi).
// beta = 1 - alpha (UnitF) ve ustel 1 / dpp (UnitF; dpp >= 1): powf_unit alaninda (sadik, < 1 ulp).
fn opaque_linearized(alpha: UnitF, linearize: float, sum_dabs: float):<> float = let
    val @(lin_on, lin) = posf_gt_test(linearize, FL_0_001())
in
    if lin_on then let
        val dabs_per_pixel = geone_floor(f_mul(sum_dabs, 2.0f))
        val dpp = geone_affine(lin, dabs_per_pixel)
        val beta_dab = nzf_val(powf_unit(unitf_compl(alpha), unitf_recip(dpp)))
    in
        f_sub(1.0f, beta_dab)
    end else
        nzf_val(alpha)
end

// Anti-alias: dab'in yumusak kenari en az min_fadeout piksel olacak sekilde yaricap/sertlik (libmypaint ifadesi,
// ayni islem sirasi). Paydalar tiptedir: opt_rad + min/2 > 0 (posf_aa_opt / posf_plus_half: yaricap > 0, sertlik
// [0, 1]); 1 - final_h binary32'de tam 0 olabilir (opt >> min/2 iken h_calc 1.0'a yuvarlanir) ve bu durum tipli
// daldir (nzf_eq0_test): dab sinirsizdir (DabUnbounded; libmypaint'te min_fadeout / 0 = +inf yaricap).
typedef DabShape = @{
    extent = DabExtent,
    radius = float,
    hardness = float
}

fn compute_anti_aliased_dab(radius: PosF, hardness: UnitF, min_fadeout: float):<> DabShape = let
    val r = nzf_val(radius)
    val h = nzf_val(hardness)
    val current_fadeout = f_mul(r, f_sub(1.0f, h))
    val @(aa_on, m) = posf_gt_test(min_fadeout, FL_0())
in
    if aa_on * (current_fadeout < min_fadeout) then let
        val opt_rad = posf_aa_opt(radius, hardness)
        val @(half_min, den) = posf_plus_half(opt_rad, m)
        val h_calc = nzf_div(f_sub(nzf_val(opt_rad), half_min), den)
        val final_h = nonneg_f(h_calc)
        val @(degenerate, soft) = nzf_eq0_test(f_sub(1.0f, final_h))
    in
        if degenerate then
            @{extent = DabUnbounded(), radius = min_fadeout, hardness = final_h}
        else
            @{extent = DabFinite(), radius = nzf_div(min_fadeout, soft), hardness = final_h}
    end else
        @{extent = DabFinite(), radius = r, hardness = h}
end

// Bir dab adiminin payi: @(step_ddab, frac). Kismi dab varsa adim onu tamamlar.
fn step_fraction(dabs_moved: float, dabs_todo: float):<> @(float, float) = let
    val step_ddab =
        if dabs_moved > 0.0f then
            f_sub(1.0f, dabs_moved)
        else
            1.0f
    val @(todo_on, todo) = posf_gt_test(dabs_todo, FL_1e_5())
    val frac = if todo_on then nzf_div(step_ddab, todo) else 1.0f
in
    @(step_ddab, frac)
end

// --- Firca durumunu okuyan/yazan adimlar ---

// Gercek yaricap henuz kurulmamissa (yeni firca) temel yaricapla baslatir ve dondurur.
fn ensure_actual_radius(b: BIx, base_radius: PosF, bs: &BrushRec):<!wrt> PosF = let
    val @(set, cur_rad) = radius_slot(b, bs)
in
    if set then
        cur_rad
    else let
        val () = radius_store(b, base_radius, bs)
    in
        base_radius
    end
end

fn calc_dab_rates(b: BIx, bs: &BrushRec):<> @(float, float, float) = let
    val dabs_act_st = st_get(b, StDabsPerActualRadius(), bs)
    val dabs_bas_st = st_get(b, StDabsPerBasicRadius(), bs)
    val dabs_sec_st = st_get(b, StDabsPerSecond(), bs)
    val is_zero = (dabs_act_st = 0.0f) * (dabs_bas_st = 0.0f) * (dabs_sec_st = 0.0f)
in
    if is_zero then
        @(
            val_of(b, SetDabsPerActualRadius(), bs),
            val_of(b, SetDabsPerBasicRadius(), bs),
            val_of(b, SetDabsPerSecond(), bs)
        )
    else
        @(dabs_act_st, dabs_bas_st, dabs_sec_st)
end

// Dab sayiminin sure argumani (E9): sentetik adimda zaman dab'i yoktur (dabs_needed'in sure terimi dt * dabs_sec;
// dt baska yerde kullanilmaz).
fn count_dt(step: StepTime, dt: float):<> float =
    case+ step of
    | StepReal() => dt
    | StepSynthetic() => 0.0f

fn count_dabs_to(b: BIx, x: float, y: float, dt: float, bs: &BrushRec):<!wrt> float = let
    val base_radius = clamp_radius(fm_expf(base_of(b, SetRadiusLogarithmic(), bs)))
    val actual_rad = ensure_actual_radius(b, base_radius, bs)
    val dx = f_sub(x, st_get(b, StX(), bs))
    val dy = f_sub(y, st_get(b, StY(), bs))
in
    dabs_needed(fm_hypotf(dx, dy), actual_rad, base_radius, dt, calc_dab_rates(b, bs))
end

// Notr girdi tablosu (toplam): aygitin ya da motorun sinyal vermedigi girdinin libmypaint anlamindaki degeri. Egim yok =
// kalem dik: tilt_declination 90, declination x/y 90, ascension 0 (libmypaint stroke_to, xtilt = ytilt = 0); govde donmesi
// yok: barrel_rotation 0. Yon girdileri (direction, direction_angle, attack_angle) motorun hesaplamadigi girdilerdir
// (kabul edilmis eksik E4; scripts/check_settings.py INPUT_GAPS): 0. Cercevede hesaplanan girdiler (basinc, rastgele,
// vurus, hiz, custom, izgara, zoom, yaricap) bu tabloyu kullanmaz; degerleri vurus baslangicindaki (durum 0) degerdir.
fn input_neutral(id: InputId):<> float =
    case+ id of
    | InPressure() => 0.0f
    | InRandom() => 0.0f
    | InStroke() => 0.0f
    | InDirection() => 0.0f
    | InTiltDeclination() => 90.0f
    | InTiltAscension() => 0.0f
    | InSpeed1() => 0.0f
    | InSpeed2() => 0.0f
    | InCustom() => 0.0f
    | InDirectionAngle() => 0.0f
    | InAttackAngle() => 0.0f
    | InTiltDeclinationX() => 90.0f
    | InTiltDeclinationY() => 90.0f
    | InGridmapX() => 0.0f
    | InGridmapY() => 0.0f
    | InViewzoom() => 0.0f
    | InBrushRadius() => 0.0f
    | InBarrelRotation() => 0.0f

fn input_frame(b: BIx, cur_p: float, viewzoom: float, base_radius_log: float, bs: &BrushRec):<!wrt> InputFrame = let
    val gain = fm_expf(base_of(b, SetPressureGainLog(), bs))
    val gscale = fm_expf(val_of(b, SetGridmapScale(), bs))
    val rnd = double2float_round(rng_double_next(rng_of(b), bs.g_rngs))
in
    @{
        pressure = f_mul(cur_p, gain),
        random = rnd,
        stroke = st_get(b, StStroke(), bs),
        direction = input_neutral(InDirection()),
        tiltdeclination = input_neutral(InTiltDeclination()),
        tiltascension = input_neutral(InTiltAscension()),
        speed1 = speed_input(base_of(b, SetSpeed1Gamma(), bs), st_get(b, StNormSpeed1Slow(), bs)),
        speed2 = speed_input(base_of(b, SetSpeed2Gamma(), bs), st_get(b, StNormSpeed2Slow(), bs)),
        custom = st_get(b, StCustomInput(), bs),
        directionangle = input_neutral(InDirectionAngle()),
        attackangle = input_neutral(InAttackAngle()),
        tiltdeclinationx = input_neutral(InTiltDeclinationX()),
        tiltdeclinationy = input_neutral(InTiltDeclinationY()),
        gridmapx = grid_coord(st_get(b, StActualX(), bs), gscale, val_of(b, SetGridmapScaleX(), bs)),
        gridmapy = grid_coord(st_get(b, StActualY(), bs), gscale, val_of(b, SetGridmapScaleY(), bs)),
        // viewzoom_input zoom'u kendisi 0.01'e oturtur.
        viewzoom = viewzoom_input(base_radius_log, viewzoom),
        brushradius = base_radius_log,
        barrelrotation = input_neutral(InBarrelRotation())
    }
end

fun eval_mapping_slot
    {i:nat | i <= MINEPAINT_BRUSH_SETTINGS_COUNT}
    .<MINEPAINT_BRUSH_SETTINGS_COUNT-i>.
(b: BIx, in_p: &(@[float][MAPPING_INPUTS]), i: int(i), bs: &BrushRec):<!wrt> void =
    if i < MINEPAINT_BRUSH_SETTINGS_COUNT then let
        val v = minepaint_mapping_calculate(map_slot(b, i), in_p, bs.g_maps)
        val () = val_set(b, i, v, bs)
    in
        eval_mapping_slot(b, in_p, i + 1, bs)
    end else
        ()

fn eval_mappings(b: BIx, in_p: &(@[float][MAPPING_INPUTS]), bs: &BrushRec):<!wrt> void =
    eval_mapping_slot(b, in_p, 0, bs)

// Gercek konum hedef konumu dab basina yavaslatilmis olarak izler.
fn track_actual_position(
    b: BIx,
    cur_x: float,
    cur_y: float,
    step_ddab: float,
    bs: &BrushRec
):<!wrt> void = let
    val fac = f_sub(1.0f, engine_exp_decay(val_of(b, SetSlowTrackingPerDab(), bs), step_ddab))
    val old_act_x = st_get(b, StActualX(), bs)
    val old_act_y = st_get(b, StActualY(), bs)
    val () = st_set(b, StActualX(), follow(old_act_x, cur_x, fac), bs)
in
    st_set(b, StActualY(), follow(old_act_y, cur_y, fac), bs)
end

// Yavaslatilmis hiz durumu (StNormSpeed1Slow/2Slow) anlik hizi zaman sabitine gore izler.
fn track_speed(
    b: BIx,
    st: BrushState,
    slowness: SettingId,
    norm_speed: float,
    dt: float,
    bs: &BrushRec
):<!wrt> void = let
    val fac = f_sub(1.0f, engine_exp_decay(val_of(b, slowness, bs), dt))
in
    st_set(b, st, follow(st_get(b, st, bs), norm_speed, fac), bs)
end

// Adimin gercek yaricapi (hesaplanmis ayardan, kirpilmis: NzF(1)).
fn step_radius(b: BIx, bs: &BrushRec):<> PosF =
    clamp_radius(fm_expf(val_of(b, SetRadiusLogarithmic(), bs)))

// Adimin geometrisini durumlara yazar; yaricap cagirandan gelir (motion_step ayni degeri dab'a tipli verir, durum
// yuvasindan geri okumaz).
fn update_actual_geometry(b: BIx, radius: PosF, bs: &BrushRec):<!wrt> void = let
    val () = radius_store(b, radius, bs)
    val () = st_set(b, StActualEllipticalDabRatio(), val_of(b, SetEllipticalDabRatio(), bs), bs)
in
    st_set(b, StActualEllipticalDabAngle(), val_of(b, SetEllipticalDabAngle(), bs), bs)
end

fn advance_pose(
    b: BIx,
    step_dx: float,
    step_dy: float,
    step_dpress: float,
    viewzoom: float,
    bs: &BrushRec
):<!wrt> @(float, float, float) = let
    val cur_x = f_add(st_get(b, StX(), bs), step_dx)
    val cur_y = f_add(st_get(b, StY(), bs), step_dy)
    val cur_p = nonneg_f(f_add(st_get(b, StPressure(), bs), step_dpress))
    val () = st_set(b, StX(), cur_x, bs)
    val () = st_set(b, StY(), cur_y, bs)
    val () = st_set(b, StPressure(), cur_p, bs)
    val () = st_set(b, StViewzoom(), viewzoom, bs)
in
    @(cur_x, cur_y, cur_p)
end

// libmypaint: STATE(CUSTOM_INPUT) += (SETTING(CUSTOM_INPUT) - STATE(CUSTOM_INPUT)) * (1 - exp_decay(
// SETTING(CUSTOM_INPUT_SLOWNESS), 0.1)); hesaplanmis ayarlardan SONRA (custom girdisi bir sonraki adimda okunur). Durum
// vurus baslangicinda 0'dir (restart_stroke clear_states).
fn custom_input_follow(b: BIx, bs: &BrushRec):<!wrt> void = let
    val fac = f_sub(1.0f, engine_exp_decay(val_of(b, SetCustomInputSlowness(), bs), 0.1f))
in
    st_set(b, StCustomInput(), follow(st_get(b, StCustomInput(), bs), val_of(b, SetCustomInput(), bs), fac), bs)
end

fn eval_step_inputs(b: BIx, cur_p: float, viewzoom: float, bs: &BrushRec):<!wrt> void = let
    val f = input_frame(b, cur_p, viewzoom, base_of(b, SetRadiusLogarithmic(), bs), bs)
    // Dizi sirasi input_id.sats kurucu sirasidir (input_ix; scripts/check_settings.py S006).
    var inbuf = @[float][MAPPING_INPUTS](
        f.pressure, f.random, f.stroke, f.direction, f.tiltdeclination, f.tiltascension, f.speed1, f.speed2, f.custom,
        f.directionangle, f.attackangle, f.tiltdeclinationx, f.tiltdeclinationy, f.gridmapx, f.gridmapy, f.viewzoom,
        f.brushradius, f.barrelrotation
    )
    val () = eval_mappings(b, inbuf, bs)
in
    custom_input_follow(b, bs)
end

// Dab oranlarini durum alanlarina kopyalar; kaynak: hesaplanmis degerler (mirror) ya da taban degerler (seed).
fn mirror_dab_rates(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = st_set(b, StDabsPerBasicRadius(), val_of(b, SetDabsPerBasicRadius(), bs), bs)
    val () = st_set(b, StDabsPerActualRadius(), val_of(b, SetDabsPerActualRadius(), bs), bs)
in
    st_set(b, StDabsPerSecond(), val_of(b, SetDabsPerSecond(), bs), bs)
end

fn seed_dab_rates(b: BIx, bs: &BrushRec):<!wrt> void = let
    val () = st_set(b, StDabsPerBasicRadius(), base_of(b, SetDabsPerBasicRadius(), bs), bs)
    val () = st_set(b, StDabsPerActualRadius(), base_of(b, SetDabsPerActualRadius(), bs), bs)
in
    st_set(b, StDabsPerSecond(), base_of(b, SetDabsPerSecond(), bs), bs)
end

// libmypaint: stroke += norm_dist * exp(-stroke_duration_log); 1 + holdtime asilinca sarar (>= 10.9: 1.0'da tutulur).
// Vurus 0'dan baslar (restart_stroke): holdtime'li fircalar (hard_sting, leaves) 0 -> 1 inceltmeyi buradan alir;
// stroke hic ilerlemezse opaklik/yaricap egrileri bir noktada donup firca cizmez.
fn update_stroke(b: BIx, norm_dist: float, bs: &BrushRec):<!wrt> void = let
    val freq = fm_expf(f_sub(0.0f, val_of(b, SetStrokeDurationLog(), bs)))
    val acc = nnf_floor0(f_add(st_get(b, StStroke(), bs), f_mul(norm_dist, freq)))
    val wrap = posf_lit_plus(FL_1(), nnf_floor0(val_of(b, SetStrokeHoldtime(), bs)))
    val s = nzf_val(acc)
    val w = nzf_val(wrap)
in
    if g0float_gt(s, w) then (
        if g0float_gt(w, 10.9f) then st_set(b, StStroke(), 1.0f, bs)
        else st_set(b, StStroke(), nzf_val(nnf_floor0(fm_fmodf(acc, wrap))), bs)
    ) else
        st_set(b, StStroke(), s, bs)
end

fn update_states(
    b: BIx,
    step_ddab: float,
    step_dx: float,
    step_dy: float,
    step_dpress: float,
    step_dtime: float,
    viewzoom: float,
    bs: &BrushRec
):<!wrt> void = let
    val @(dt_unset, dt_in) = posf_le_test(step_dtime, FL_0())
    val dt = if dt_unset then posf_lit(FL_0_001()) else dt_in
    val @(cur_x, cur_y, cur_p) = advance_pose(b, step_dx, step_dy, step_dpress, viewzoom, bs)
    val norm_speed =
        fm_hypotf(f_mul(nzf_div(step_dx, dt), viewzoom), f_mul(nzf_div(step_dy, dt), viewzoom))
    val () = eval_step_inputs(b, cur_p, viewzoom, bs)
    val () = mirror_dab_rates(b, bs)
    val () = track_actual_position(b, cur_x, cur_y, step_ddab, bs)
    val () = track_speed(b, StNormSpeed1Slow(), SetSpeed1Slowness(), norm_speed, nzf_val(dt), bs)
    val () = track_speed(b, StNormSpeed2Slow(), SetSpeed2Slowness(), norm_speed, nzf_val(dt), bs)
    val base_radius = clamp_radius(fm_expf(base_of(b, SetRadiusLogarithmic(), bs)))
    val norm_dist =
        f_mul(
            fm_hypotf(
                nzf_div(nzf_div(step_dx, dt), base_radius),
                nzf_div(nzf_div(step_dy, dt), base_radius)
            ),
            nzf_val(dt)
        )
in
    update_stroke(b, norm_dist, bs)
end

fn compute_opaque_final(b: BIx, bs: &BrushRec):<> float = let
    val alpha = opaque_clamped(val_of(b, SetOpaque(), bs), val_of(b, SetOpaqueMultiply(), bs))
    val sum_dabs =
        f_add(st_get(b, StDabsPerActualRadius(), bs), st_get(b, StDabsPerBasicRadius(), bs))
in
    opaque_linearized(alpha, base_of(b, SetOpaqueLinearize(), bs), sum_dabs)
end

fn dab_jitter(b: BIx, bs: &BrushRec):<!wrt> @(float, float) = let
    val jitter = val_of(b, SetOffsetByRandom(), bs)
    val amp = if g0float_gt(jitter, 0.0f) then jitter else 0.0f
    val spread = f_mul(amp, fm_expf(base_of(b, SetRadiusLogarithmic(), bs)))
in
    if g0float_gt(amp, 0.0f) then let
        val jx = f_mul(rand_gauss(rng_of(b), bs.g_rngs), spread)
        val jy = f_mul(rand_gauss(rng_of(b), bs.g_rngs), spread)
    in
        @(jx, jy)
    end else
        @(0.0f, 0.0f)
end

fn dab_color(b: BIx, bs: &BrushRec):<> @(float, float, float) =
    engine_hsv_to_rgb(
        base_of(b, SetColorH(), bs),
        base_of(b, SetColorS(), bs),
        base_of(b, SetColorV(), bs)
    )

fn dab_shape(b: BIx, radius: PosF, bs: &BrushRec):<> DabShape =
    compute_anti_aliased_dab(
        radius,
        unitf_clamp(val_of(b, SetHardness(), bs)),
        val_of(b, SetAntiAliasing(), bs)
    )

// Adimin dab'i: opaklik, jitter (RNG), konum, renk, sekil. Firca durumuna yalniz rng (ilk kullanimda rng
// kurulumu) ve RNG ilerlemesi yazar; dab cizimi kabugun isidir (canvas/dab_driver.dats).
fn dab_of(b: BIx, radius: PosF, bs: &BrushRec):<!wrt> Dab = let
    val opaque_final = compute_opaque_final(b, bs)
    val @(jx, jy) = dab_jitter(b, bs)
    val x = f_add(st_get(b, StActualX(), bs), jx)
    val y = f_add(st_get(b, StActualY(), bs), jy)
    val @(color_r, color_g, color_b) = dab_color(b, bs)
    val shape = dab_shape(b, radius, bs)
    val aspect = nzf_val(geone_floor(st_get(b, StActualEllipticalDabRatio(), bs)))
    val angle = st_get(b, StActualEllipticalDabAngle(), bs)
in
    @{
        x = x,
        y = y,
        radius = @{wpx = shape.radius},
        rgb = @{sr = color_r, sg = color_g, sb = color_b},
        opaque = opaque_final,
        hardness = shape.hardness,
        aspect = aspect,
        angle = @{deg = angle},
        extent = shape.extent
    }
end

// Vurusu yeniden baslatir: konum/basinc hedefe oturur, yaricap ve dab oranlari taban degerlerden kurulur.
fn restart_stroke(b: BIx, x: float, y: float, p_clean: float, bs: &BrushRec):<!wrt> void = let
    val () = reset_clear(b, bs)
    val () = clear_states(b, bs)
    val () = st_set(b, StX(), x, bs)
    val () = st_set(b, StY(), y, bs)
    val () = st_set(b, StActualX(), x, bs)
    val () = st_set(b, StActualY(), y, bs)
    val () = st_set(b, StPressure(), p_clean, bs)
    val () = st_set(b, StStroke(), 0.0f, bs)
    val () = radius_store(b, clamp_radius(fm_expf(base_of(b, SetRadiusLogarithmic(), bs))), bs)
in
    seed_dab_rates(b, bs)
end

fn step_deltas(
    b: BIx,
    frac: float,
    target_x: float,
    target_y: float,
    p_clean: float,
    bs: &BrushRec
):<> @(float, float, float) =
    @(
        f_mul(frac, f_sub(target_x, st_get(b, StX(), bs))),
        f_mul(frac, f_sub(target_y, st_get(b, StY(), bs))),
        f_mul(frac, f_sub(p_clean, st_get(b, StPressure(), bs)))
    )

// Bir dab adimi: durumlari ilerletir, dab'i hesaplar; kalan sure ve sonraki dab sayisiyla yeni hareket durumunu
// dondurur. Islem sirasi eski "hesapla + ciz" adimiyla aynidir (dab hesabi count_dabs_to'dan once).
fn motion_step(b: BIx, m: Motion, bs: &BrushRec):<!wrt> @(Dab, Motion) = let
    val @(step_ddab, frac) = step_fraction(m.dabs_moved, m.dabs_todo)
    val @(step_dx, step_dy, step_dpress) =
        step_deltas(b, frac, m.target_x, m.target_y, m.pressure, bs)
    val step_dt_float = f_mul(frac, double2float_round(m.dtime_left))
    val () =
        update_states(b, step_ddab, step_dx, step_dy, step_dpress, step_dt_float, m.viewzoom, bs)
    val radius = step_radius(b, bs)
    val () = update_actual_geometry(b, radius, bs)
    val () = st_set(b, StFlip(), f_mul(st_get(b, StFlip(), bs), ~1.0f), bs)
    val dab = dab_of(b, radius, bs)
    val rem_dt = m.dtime_left - g0float2float_float_double(step_dt_float)
    val next_todo = count_dabs_to(b, m.target_x, m.target_y, count_dt(m.step, double2float_round(rem_dt)), bs)
in
    @(
        dab,
        @{
            target_x = m.target_x,
            target_y = m.target_y,
            pressure = m.pressure,
            viewzoom = m.viewzoom,
            dtime_left = rem_dt,
            dabs_moved = 0.0f,
            dabs_todo = next_todo,
            step = m.step
        }
    )
end

fn smoothed_target(
    b: BIx,
    x: float,
    y: float,
    dt_float: float,
    bs: &BrushRec
):<> @(float, float) = let
    val fac =
        f_sub(1.0f, engine_exp_decay(val_of(b, SetSlowTracking(), bs), f_mul(100.0f, dt_float)))
in
    @(follow(st_get(b, StX(), bs), x, fac), follow(st_get(b, StY(), bs), y, fac))
end

// Hareketin kalan kismini isler: kalan dab/sure durumlarini yazar.
fn motion_finish(b: BIx, m: Motion, bs: &BrushRec):<!wrt> void = let
    val end_dx = f_sub(m.target_x, st_get(b, StX(), bs))
    val end_dy = f_sub(m.target_y, st_get(b, StY(), bs))
    val end_dpress = f_sub(m.pressure, st_get(b, StPressure(), bs))
    val () = update_states(
        b,
        m.dabs_todo,
        end_dx,
        end_dy,
        end_dpress,
        double2float_round(m.dtime_left),
        m.viewzoom,
        bs
    )
    val () = update_actual_geometry(b, step_radius(b, bs), bs)
in
    st_set(b, StPartialDabs(), f_add(m.dabs_moved, m.dabs_todo), bs)
end

// Hareketin baslangici: yumusatilmis hedef, ilk dab sayisi, onceki hareketten kalan kismi dab. Dab dongusu
// (hareket basina tavan MAX_DABS_PER_MOTION dahil) kabuktadir: canvas/dab_driver.dats.
fn motion_begin(
    b: BIx,
    x: float,
    y: float,
    p_clean: float,
    dt_clean: double,
    viewzoom: float,
    step: StepTime,
    bs: &BrushRec
):<!wrt> Motion = let
    val @(target_x, target_y) = smoothed_target(b, x, y, double2float_round(dt_clean), bs)
    val init_todo = count_dabs_to(b, target_x, target_y, count_dt(step, double2float_round(dt_clean)), bs)
    val init_moved = st_get(b, StPartialDabs(), bs)
in
    @{
        target_x = target_x,
        target_y = target_y,
        pressure = p_clean,
        viewzoom = viewzoom,
        dtime_left = dt_clean,
        dabs_moved = init_moved,
        dabs_todo = init_todo,
        step = step
    }
end

// Vurus olayinin turu (StrokeKind, brush_view.sats): yeniden baslatma (uzun ara > 5 sn ya da bekleyen reset) ya da
// hareket.
fn stroke_kind(b: BIx, dtime: double, bs: &BrushRec):<> StrokeKind =
    if (dtime > 5.0) || reset_pending(b, bs) then
        StrokeRestart()
    else
        StrokeMotion()

// --- Tipli (b < n) cekirdek giris noktalari: bildirimleri brush_internal.sats'ta, draw_engine.dats
// sarmalar ---

implement brush_live_reset(b, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = reset_mark(b, bs)
    prval () = fold@(ba)
in
    ()
end

implement brush_live_set_base_value(b, id, v, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = brush_set_base_value(b, id, v, bs)
    prval () = fold@(ba)
in
    ()
end

implement brush_live_get_base_value(b, id, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val r = base_of(b, id, bs)
    prval () = fold@(ba)
in
    r
end

implement brush_live_smoothed(b, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val r = @(st_get(b, StX(), bs), st_get(b, StY(), bs))
    prval () = fold@(ba)
in
    r
end

implement brush_live_apply_startup(b, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = brush_apply_startup(b, bs)
    prval () = fold@(ba)
in
    ()
end

implement brush_live_stroke_kind(b, dtime, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val k = stroke_kind(b, dtime, bs)
    prval () = fold@(ba)
in
    k
end

implement brush_live_restart(b, x, y, pressure, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = restart_stroke(b, x, y, nonneg_f(pressure), bs)
    prval () = fold@(ba)
in
    ()
end

implement brush_live_motion_begin(b, x, y, pressure, dtime, viewzoom, step, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val dt_clean = if dtime <= 0.0 then 0.0001 else dtime
    val m = motion_begin(b, x, y, nonneg_f(pressure), dt_clean, viewzoom, step, bs)
    prval () = fold@(ba)
in
    m
end

implement brush_live_motion_step(b, m, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val r = motion_step(b, m, bs)
    prval () = fold@(ba)
in
    r
end

implement brush_live_motion_finish(b, m, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = motion_finish(b, m, bs)
    prval () = fold@(ba)
in
    ()
end

// Saf: firca durumuna bakmaz (eski dab_loop kosulu).
implement minepaint_brush_motion_pending(m) = f_add(m.dabs_moved, m.dabs_todo) >= 1.0f

// --- Katalog yukleme yuzu (brush_load.sats): tutamac tipte b < n (yasayan firca), ayristirma yok ---

// Canli ayar yazicisiyla ayni is (brush_live_set_base_value); ayri ext# adi refdiff'in --wrap kancasi icindir.
implement draw_engine_brush_set_base_value(b, id, v, ba) = brush_live_set_base_value(b, id, v, ba)

implement draw_engine_brush_set_mapping_n(b, setting, input, n, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = brush_set_mapping_n(b, setting, input, n, bs)
    prval () = fold@(ba)
in
    ()
end

implement draw_engine_brush_set_mapping_point(b, setting, input, index, x, y, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = brush_set_mapping_point(b, setting, input, index, x, y, bs)
    prval () = fold@(ba)
in
    ()
end

implement draw_engine_brush_prepare_load(b, ba) = let
    val+ @BRUSH_BOX(_, bs) = ba
    val () = reset_settings(b, KeepColor(), bs)
    val () = reset_mark(b, bs)
    prval () = fold@(ba)
in
    ()
end

// --- Arena yuzu: yeni firca, ilk firca (brush_view.sats) ---

// Sonraki yuva n (tipte n < BRUSH_CAP) kurulur ve arena n+1 fircali olur. Eski bos yuva taramasiyla ayni yuvayi
// verir: firca yok edilmedigi icin ilk bos yuva her zaman n'dir.
implement minepaint_brush_new{n}(ba) = let
    val+ @BRUSH_BOX(cnt, bs) = ba
    val n = cnt
    val () = brush_create(n, bs)
    val () = cnt := n + 1
    prval () = fold@(ba)
in
    n
end

implement brush_first(ba) = 0
