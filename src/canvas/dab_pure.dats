// src/canvas/dab_pure.dats
// SAF (M008): dab cizim karari ve komutu (canvas/dab_pure.sats). Etki kaniti ve GL yoktur; float islem sirasi eski
// gl_surface.dats ifadeleriyle aynidir, tek istisna glRotatef acisi (dab_angle_deg: Dab.angle derece, 360 moduna
// kesin indirgeme; 2026-12-15 kullanici kararlari).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "draw_engine/brush_view.sats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "sys/fmath.sats"
staload "canvas/dab_pure.sats"

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

fn f_gt(a: float, b: float):<> bool = g0float_gt_float(a, b)

fn f_lt(a: float, b: float):<> bool = g0float_lt_float(a, b)

// Silgi dab'i 4 kat genis cizilir.
fn mode_radius(mode: DrawMode, radius: WorldPx):<> float =
    case+ mode of
    | DrawErase() => f_mul(radius.wpx, 4.0f)
    | DrawPaint() => radius.wpx

implement premul_of(c, a) = @{pr = f_mul(c.sr, a), pg = f_mul(c.sg, a), pb = f_mul(c.sb, a), pa = a}

// Silgi yalniz alfayi kullanir (GL_ZERO, 1 - src_a): rengi siyahtir.
fn erase_rgb():<> StraightRgb = @{sr = 0.0f, sg = 0.0f, sb = 0.0f}

// Alfa a ile dab rengi: silgide siyah (yalniz alfa onemli), boyada dab rengi; ikisi de premul_of ile on-carpilir.
fn dab_rgba(mode: DrawMode, c: StraightRgb, a: float):<> PremulRgba =
    case+ mode of
    | DrawErase() => premul_of(erase_rgb(), a)
    | DrawPaint() => premul_of(c, a)

fn dab_fan(mode: DrawMode, d: Dab, radius: float, a_inner: float, a_outer: float):<> DabFan =
    @{
        radius = radius,
        inner = dab_rgba(mode, d.rgb, a_inner),
        outer = dab_rgba(mode, d.rgb, a_outer)
    }

// Buyuk aciyi 360 modunu koruyarak kucultur: s >= lim ise s * 2^-12k (kesin olcekleme). lim = 2^(26 + 12 k): s >= lim
// float'i 2^(3 + 12 k)'nin tam katidir, s * 2^-12k = 8 u (u tamsayi) ve 2^12 = 1 (mod 45) oldugundan
// s = 8 u 2^12k = 8 u = s * 2^-12k (mod 360).
fn deg_fold(s: float, lim: float, scale: float):<> float =
    if f_lt(s, lim) then s else f_mul(s, scale)

// s'yi c = 45 2^j (j = 3: 360; j = 18: 360 2^15) moduna KESIN indirger; kosul s < 2^15 c, s'nin ulp'u <= 2^j.
// k = floor(s * fl(1 / c)) gercek tabandan en cok 1 sapar (s / c < 2^15, goreli hata < 2^-23 -> mutlak < 2^-8);
// c k kesin (45 k < 2^21). s - c k kesin: s < 2 c'de k <= 2 ve Sterbenz (k = 1: c / 2 <= s <= 2 c; k = 2: s >= c);
// s >= 2 c'de iki islenen de ulp(s)'nin kati, |s - c k| < 2 c ve 24 biti asmaz. Duzeltme (+c / -c) sonucu gercek
// kalandir (fmod sonucu temsil edilebilir), yani kesin. NaN / inf -> NaN.
fn deg_mod(s: float, c: float, inv_c: float):<> float = let
    val t = f_sub(s, f_mul(c, fm_floorf(f_mul(s, inv_c))))
in
    if f_lt(t, 0.0f) then f_add(t, c)
    else if f_lt(t, c) then t
    else f_sub(t, c)
end

// glRotatef acisi: angle (DERECE, libmypaint elliptical_dab_angle birimi) 360 moduna KESIN indirgenir; her angle icin
// sonlu ve (-360, 360) icinde, isaret angle'inki. h = |angle| < 360 ise h. Degilse dort deg_fold (2^-96, 2^-48, 2^-24,
// 2^-12) h'yi 360 modunu koruyarak 2^38'in altina indirir, deg_mod once c = 360 2^15'e (s < 2^38 < 2^15 c), sonra
// c = 360'a (s < 360 2^15) indirger. Sonuc fmod(|angle|, 360) ile tum 2^32 float girdide bit bit aynidir (2026-12-15
// tam sayim). angle NaN ya da +-inf: NaN, aci 0 (donme yok). Tam sayim: tests/dab_angle; CBMC araligi:
// tests/proofs/kern_canvas.c p_dab_angle_deg.
fn dab_angle_deg(angle: float):<> float = let
    val h = nzf_val(nnf_abs(angle))
    val r =
        if f_lt(h, 360.0f) then h
        else let
            val s1 = deg_fold(h, 5.316912e36f, 1.26217745e-29f)
            val s2 = deg_fold(s1, 1.8889466e22f, 3.5527137e-15f)
            val s3 = deg_fold(s2, 1.1258999e15f, 5.9604645e-8f)
            val s4 = deg_fold(s3, 2.748779e11f, 2.4414062e-4f)
        in
            deg_mod(deg_mod(s4, 11796480.0f, 8.477105e-8f), 360.0f, 2.7777778e-3f)
        end
in
    if not(f_lt(r, 360.0f)) then 0.0f
    else if f_lt(angle, 0.0f) then f_sub(0.0f, r)
    else r
end

// Elips: aspect > 1 dikey eksen 1/aspect; (0.001, 1) araligi yatay eksen aspect; digerlerinde olcek yok.
fn dab_xform(d: Dab):<> DabXform = let
    val angle_deg = dab_angle_deg(d.angle.deg)
    val rotate = angle_deg != 0.0f
    val aspect = d.aspect
    val @(tall, tall_aspect) = posf_gt_test(aspect, FL_1())
in
    if tall then
        @{
            x = d.x,
            y = d.y,
            rotate = rotate,
            angle_deg = angle_deg,
            scale = true,
            sx = 1.0f,
            sy = nzf_div(1.0f, tall_aspect)
        }
    else if f_gt(aspect, 0.001f) && f_lt(aspect, 1.0f) then
        @{
            x = d.x,
            y = d.y,
            rotate = rotate,
            angle_deg = angle_deg,
            scale = true,
            sx = aspect,
            sy = 1.0f
        }
    else
        @{
            x = d.x,
            y = d.y,
            rotate = rotate,
            angle_deg = angle_deg,
            scale = false,
            sx = 1.0f,
            sy = 1.0f
        }
end

implement dab_command(mode, d) = let
    val actual_radius = mode_radius(mode, d.radius)
in
    @{
        mode = mode,
        xform = dab_xform(d),
        shade = @{rgb = d.rgb, opaque = d.opaque, hardness = d.hardness},
        hard = f_gt(d.hardness, 0.001f),
        hard_fan = dab_fan(mode, d, f_mul(actual_radius, d.hardness), d.opaque, d.opaque),
        soft_fan = dab_fan(mode, d, actual_radius, d.opaque, 0.0f)
    }
end

// Yelpaze acisinin cos/sin tablolari: i. deger, GERCEK cos(2 pi i / 16) ve sin(2 pi i / 16) degerinin en yakina-cifte
// yuvarlanmis binary32'sidir (MPFR ile uretildi: 2 i / 16 ikili kesirken mpfr_cospi/mpfr_sinpi, kesin degerler 0, +-1
// dahil; kalanlar 600 bitte, 2^-560 araliginda kararli yuvarlama denetimiyle). Ondalik metin en kisa gidis-donus
// yazimidir. Indeks tipte [0, FAN_SEGMENTS]; libm cagrisi ve aci hesabi yoktur.
fn fan_cos{i:nat | i <= 16}(i: int(i)):<> float =
    case+ i of
    | 0 => 1.0f
    | 1 => 0.9238795f
    | 2 => 0.70710677f
    | 3 => 0.38268343f
    | 4 => 0.0f
    | 5 => ~0.38268343f
    | 6 => ~0.70710677f
    | 7 => ~0.9238795f
    | 8 => ~1.0f
    | 9 => ~0.9238795f
    | 10 => ~0.70710677f
    | 11 => ~0.38268343f
    | 12 => 0.0f
    | 13 => 0.38268343f
    | 14 => 0.70710677f
    | 15 => 0.9238795f
    | _i => 1.0f

fn fan_sin{i:nat | i <= 16}(i: int(i)):<> float =
    case+ i of
    | 0 => 0.0f
    | 1 => 0.38268343f
    | 2 => 0.70710677f
    | 3 => 0.9238795f
    | 4 => 1.0f
    | 5 => 0.9238795f
    | 6 => 0.70710677f
    | 7 => 0.38268343f
    | 8 => 0.0f
    | 9 => ~0.38268343f
    | 10 => ~0.70710677f
    | 11 => ~0.9238795f
    | 12 => ~1.0f
    | 13 => ~0.9238795f
    | 14 => ~0.70710677f
    | 15 => ~0.38268343f
    | _i => 0.0f

implement fan_vertex(radius, i) = @(f_mul(radius, fan_cos(i)), f_mul(radius, fan_sin(i)))

// --- Tile koordinatlari: float dunya koordinatindan tipli araliga BIR kez cevrilir ---
// v + offset float'ta hesaplanir (eski ifadenin ic kismi); piksel tabani float_floor_try ile BIR kez tamsayiya cevrilir
// (NaN, sonsuz ve |taban| > TILE_PX_LIM aralik disidir: C'de tanimsiz float->int yok), tile = taban / 1024 (taban bolmesi,
// bounded_fdiv1024). Ust sinir TILE_COORD_MAX tile'inin son pikselidir (TILE_COORD_MAX * 1024 + 1023); alt sinir tile
// -TILE_COORD_MAX - 1'e dusen pikselleri de alir, bu tile asagida tamsayi karsilastirmayla reddedilir.
// Aralik disi koordinat @(false, 0) ile reddedilir (sessiz kirpma yok).
#define TILE_PX_LIM 1073742847

// Tipte: reddedilirse (false) koordinat 0'dir (b || c == 0).
fn tile_of(v: float, offset: float):<> [b:bool][c:int |
    ~TILE_COORD_MAX <= c;
    c <= TILE_COORD_MAX;
    b || c == 0
] @(bool(b), int(c)) = let
    val @(ok, px) = float_floor_try(f_add(v, offset), TILE_PX_LIM)
    val t = bounded_fdiv1024(px)
in
    if ok * (t >= ~TILE_COORD_MAX) * (t <= TILE_COORD_MAX) then
        @(true, t)
    else
        @(false, 0)
end

// Bir dab'in eksen basina en cok kac tile kapladigi: motorun en buyuk dab'i (yaricap 1000, silgide 4 kat) 9
// tile'a sigar. Daha genis aralik (bozuk yaricap) dab'i reddeder; tile dongusu boylece sinirli kalir.
#define DAB_TILE_SPAN_MAX 16

// Dab'in kapladigi tile dikdortgeni: @(gecerli_mi, min_tx, max_tx, min_ty, max_ty). Gecersizse (aralik disi /
// NaN koordinat ya da asiri genis dab) @(false, 0, 0, 0, 0).
// Tipte: gecersizse dort koordinat da 0'dir (b || c == 0).
typedef TileBounds =
    [b:bool][x0,x1,y0,y1:int |
        ~TILE_COORD_MAX <= x0;
        x0 <= TILE_COORD_MAX;
        ~TILE_COORD_MAX <= x1;
        x1 <= TILE_COORD_MAX;
        ~TILE_COORD_MAX <= y0;
        y0 <= TILE_COORD_MAX;
        ~TILE_COORD_MAX <= y1;
        y1 <= TILE_COORD_MAX;
        b || x0 == 0;
        b || x1 == 0;
        b || y0 == 0;
        b || y1 == 0
    ] @(bool(b), int(x0), int(x1), int(y0), int(y1))

fn calc_tile_bounds(x: float, y: float, actual_radius: float):<> TileBounds = let
    val @(ok0, min_tx) = tile_of(x, ~actual_radius)
    val @(ok1, max_tx) = tile_of(x, actual_radius)
    val @(ok2, min_ty) = tile_of(y, ~actual_radius)
    val @(ok3, max_ty) = tile_of(y, actual_radius)
    val narrow = (max_tx - min_tx <= DAB_TILE_SPAN_MAX) * (max_ty - min_ty <= DAB_TILE_SPAN_MAX)
in
    if ok0 * ok1 * ok2 * ok3 * narrow then
        @(true, min_tx, max_tx, min_ty, max_ty)
    else
        @(false, 0, 0, 0, 0)
end

fn empty_span():<> TileSpan = @{min_tx = 0, max_tx = 0, min_ty = 0, max_ty = 0}

// Cizim karari. Eski draw_dab_on sirasi: once tile siniri (gecersizse ret), sonra katman ve yaricap (yoksa islemsiz).
// Cizilen dab'in yaricapi pozitiftir, yani sonlu x icin floor((x - r) / 1024) <= floor((x + r) / 1024): ters
// aralik cizim yolunda olusmaz; olusursa (tip bunu ister) eski dongu gibi hicbir tile cizilmez (DabNoop).
// Sinirsiz dab (DabUnbounded: anti-alias paydasi 0, libmypaint'te +inf yaricap) tile sinirina girmeden reddedilir:
// eski +inf yaricap calc_tile_bounds'ta ayni karari (DabRejected) veriyordu.
fn dab_bounds(t: MpTarget, d: Dab):<> TileBounds =
    case+ d.extent of
    | DabUnbounded() => @(false, 0, 0, 0, 0)
    | DabFinite() => calc_tile_bounds(d.x, d.y, mode_radius(t.mode, d.radius))

implement dab_plan(t, d) = let
    val cmd = dab_command(t.mode, d)
    val @(ok, min_tx, max_tx, min_ty, max_ty) = dab_bounds(t, d)
in
    if not(ok) then
        @{verdict = DabRejected(), span = empty_span(), cmd = cmd}
    else if not(t.ready && (d.radius.wpx > 0.00001f)) then
        @{verdict = DabNoop(), span = empty_span(), cmd = cmd}
    else if (min_tx <= max_tx) * (min_ty <= max_ty) then
        @{
            verdict = DabDraw(),
            span = @{min_tx = min_tx, max_tx = max_tx, min_ty = min_ty, max_ty = max_ty},
            cmd = cmd
        }
    else
        @{verdict = DabNoop(), span = empty_span(), cmd = cmd}
end

implement dab_blend(mode) =
    case+ mode of
    | DrawErase() => BlendEraseScale()
    | DrawPaint() => BlendPremulOver()

implement limit_join(a, b) =
    case+ a of
    | LimitHit() => LimitHit()
    | WithinLimit() => b

implement limit_hit(a) =
    case+ a of
    | LimitHit() => true
    | WithinLimit() => false
