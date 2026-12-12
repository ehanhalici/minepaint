// src/canvas/dab_pure.dats
// SAF (M008): dab cizim karari ve komutu (canvas/dab_pure.sats). Etki kaniti ve GL yoktur; float islem sirasi eski
// gl_surface.dats ifadeleriyle aynidir (tests/canvas altin GL izi bayt bayt ayni).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "draw_engine/brush_view.sats"
staload "sys/libc.sats"
staload "sys/nzfloat.sats"
staload "canvas/dab_pure.sats"

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

fn f_gt(a: float, b: float):<> bool = g0float_gt_float(a, b)

fn f_lt(a: float, b: float):<> bool = g0float_lt_float(a, b)

// Silgi dab'i 4 kat genis cizilir.
fn mode_radius(mode: DrawMode, radius: float):<> float =
    case+ mode of
    | DrawErase() => f_mul(radius, 4.0f)
    | DrawPaint() => radius

// Alfa a ile dab rengi: silgide siyah (yalniz alfa onemli), boyada on-carpilmis renk.
fn dab_rgba(mode: DrawMode, r: float, g: float, b: float, a: float):<> Rgba =
    case+ mode of
    | DrawErase() => @{r = 0.0f, g = 0.0f, b = 0.0f, a = a}
    | DrawPaint() => @{r = f_mul(r, a), g = f_mul(g, a), b = f_mul(b, a), a = a}

fn dab_fan(mode: DrawMode, d: Dab, radius: float, a_inner: float, a_outer: float):<> DabFan =
    @{
        radius = radius,
        inner = dab_rgba(mode, d.r, d.g, d.b, a_inner),
        outer = dab_rgba(mode, d.r, d.g, d.b, a_outer)
    }

// Elips: aspect > 1 dikey eksen 1/aspect; (0.001, 1) araligi yatay eksen aspect; digerlerinde olcek yok.
fn dab_xform(d: Dab):<> DabXform = let
    val angle_deg = nzf_div(f_mul(d.angle, 180.0f), posf_lit(FL_3_14159265()))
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

fn dab_cmd(mode: DrawMode, d: Dab):<> DabCmd = let
    val actual_radius = mode_radius(mode, d.radius)
in
    @{
        mode = mode,
        xform = dab_xform(d),
        hard = f_gt(d.hardness, 0.001f),
        hard_fan = dab_fan(mode, d, f_mul(actual_radius, d.hardness), d.opaque, d.opaque),
        soft_fan = dab_fan(mode, d, actual_radius, d.opaque, 0.0f)
    }
end

implement fan_vertex(radius, i) = let
    val pi = 3.14159265358979323846f
    val theta = nzf_div(f_mul(f_mul(g0int2float_int_float(i), 2.0f), pi), posf_lit(FL_16()))
in
    @(f_mul(radius, cosf(theta)), f_mul(radius, sinf(theta)))
end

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
    val cmd = dab_cmd(t.mode, d)
    val @(ok, min_tx, max_tx, min_ty, max_ty) = dab_bounds(t, d)
in
    if not(ok) then
        @{verdict = DabRejected(), span = empty_span(), cmd = cmd}
    else if not(t.ready && (d.radius > 0.00001f)) then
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

implement limit_join(a, b) =
    case+ a of
    | LimitHit() => LimitHit()
    | WithinLimit() => b

implement limit_hit(a) =
    case+ a of
    | LimitHit() => true
    | WithinLimit() => false
