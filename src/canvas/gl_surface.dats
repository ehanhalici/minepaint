// src/MyGLSurface.dats
// Native ATS2 OpenGL Surface for MinePaint Engine (Tiled FBOs & Dab Rendering)
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
#include "sys/airlock.hats"
staload "draw_engine/surface_target.sats"
staload "canvas/gl_surface.sats"
staload "canvas/layer_box.sats"
staload "sys/libc.sats"

fn f2i(x: float): int = g0float2int_float_int(x)

fn f_sub(a: float, b: float): float = g0float_sub_float(a, b)

fn f_add(a: float, b: float): float = g0float_add_float(a, b)

fn f_mul(a: float, b: float): float = g0float_mul_float(a, b)

fn f_div(a: float, b: float): float = g0float_div_float(a, b)

fn f_gt(a: float, b: float): bool = g0float_gt_float(a, b)

fn f_lt(a: float, b: float): bool = g0float_lt_float(a, b)

// Layer / Tile FFI Fonksiyonları
staload "canvas/layer_view.sats"

// --- Nokta Cizim Mantigi ---
// Kip (DrawMode) iki davranisi secer; bayrak int yerine `case+` ile dallanilir.
// Silgi hedef alfayi oyar (GL_ZERO, 1 - src_a); boya on-carpilmis renkle ustune biner.
fn setup_blend(gio: !GL_IO | mode: DrawMode): void = let
    val () = glEnable(gio | GL_BLEND)
in
    case+ mode of
    | DrawErase() => glBlendFunc(gio | GL_ZERO, GL_ONE_MINUS_SRC_ALPHA)
    | DrawPaint() => glBlendFunc(gio | GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
end

// Alfa a ile dab rengi: silgide siyah (yalniz alfa onemli), boyada on-carpilmis renk.
fn dab_color(gio: !GL_IO | mode: DrawMode, r: float, g: float, b: float, a: float): void =
    case+ mode of
    | DrawErase() => glColor4f(gio | 0.0f, 0.0f, 0.0f, a)
    | DrawPaint() => glColor4f(gio | f_mul(r, a), f_mul(g, a), f_mul(b, a), a)

// Silgi dab'i 4 kat genis cizilir.
fn mode_radius(mode: DrawMode, radius: float): float =
    case+ mode of
    | DrawErase() => f_mul(radius, 4.0f)
    | DrawPaint() => radius

fn draw_dab_fan(
    gio: !GL_IO | mode: DrawMode,
    color_r: float,
    color_g: float,
    color_b: float,
    r_outer: float,
    a_inner: float,
    a_outer: float
): void = let
    val () = glBegin(gio | GL_TRIANGLE_FAN)
    val () = dab_color(gio | mode, color_r, color_g, color_b, a_inner)
    val () = glVertex2f(gio | 0.0f, 0.0f)
    val () = dab_color(gio | mode, color_r, color_g, color_b, a_outer)
    val PI = 3.14159265358979323846f

    fun loop{i:nat | i <= 17} .<17-i>. (gio: !GL_IO | i: int(i)): void =
        if i <= 16 then let
            val theta = f_div(f_mul(f_mul(g0int2float(i), 2.0f), PI), 16.0f)
            val () = glVertex2f(gio | f_mul(r_outer, cosf(theta)), f_mul(r_outer, sinf(theta)))
        in
            loop(gio | i + 1)
        end else
            ()

    val () = loop(gio | 0)
    val () = glEnd(gio | )
in
    ()
end

fn print_dot(
    gio: !GL_IO | mode: DrawMode,
    radius: float,
    color_r: float,
    color_g: float,
    color_b: float,
    opaque: float,
    hardness: float
): void = let
    // Renk her fan icinde (glBegin sonrasi) verilir; burada yalniz karisim kipi kurulur.
    val () = setup_blend(gio | mode)
    val actual_radius = mode_radius(mode, radius)
    val r_hard = f_mul(actual_radius, hardness)
    val () =
        if f_gt(hardness, 0.001f) then
            draw_dab_fan(gio | mode, color_r, color_g, color_b, r_hard, opaque, opaque)
    val () = draw_dab_fan(gio | mode, color_r, color_g, color_b, actual_radius, opaque, 0.0f)
in
    ()
end

fn apply_dab_transform(gio: !GL_IO | x: float, y: float, angle: float, aspect: float): void = let
    val () = glTranslatef(gio | x, y, 0.0f)
    val angle_deg = f_div(f_mul(angle, 180.0f), 3.14159265f)
    val () = if angle_deg != 0.0f then glRotatef(gio | angle_deg, 0.0f, 0.0f, 1.0f)
    val () =
        if f_gt(aspect, 1.0f) then
            glScalef(gio | 1.0f, f_div(1.0f, aspect), 1.0f)
        else if f_gt(aspect, 0.001f) && f_lt(aspect, 1.0f) then
            glScalef(gio | aspect, 1.0f, 1.0f)
        else
            ()
in
    ()
end

// Bir dab'in tum parametreleri (kilit/kanit tasimaz; saf deger).
typedef DabArgs = @{
    mode = DrawMode,
    x = float,
    y = float,
    radius = float,
    r = float,
    g = float,
    b = float,
    opaque = float,
    hardness = float,
    aspect = float,
    angle = float
}

fn render_tile_dab(gio: !GL_IO | tile: MpTile, d: DabArgs): void =
    if tile >= 0 then let
        val () = layer_bind_tile(gio | tile)
        val () = glDisable(gio | GL_TEXTURE_2D)
        val () = glDisable(gio | GL_DEPTH_TEST)
        val () = glPushMatrix(gio | )
        val () = apply_dab_transform(gio | d.x, d.y, d.angle, d.aspect)
        val () = print_dot(gio | d.mode, d.radius, d.r, d.g, d.b, d.opaque, d.hardness)
        val () = glPopMatrix(gio | )
        val () = layer_unbind_tile(gio | )
    in
        ()
    end else
        ()

fn calc_tile_bounds(x: float, y: float, actual_radius: float): @(int, int, int, int) = let
    val min_tx: int = f2i(floorf(f_div(f_sub(x, actual_radius), 1024.0f)))
    val max_tx: int = f2i(floorf(f_div(f_add(x, actual_radius), 1024.0f)))
    val min_ty: int = f2i(floorf(f_div(f_sub(y, actual_radius), 1024.0f)))
    val max_ty: int = f2i(floorf(f_div(f_add(y, actual_radius), 1024.0f)))
in
    @(min_tx, max_tx, min_ty, max_ty)
end

fn dab_tile{lh:int}(
    pf: !LAYER_LIVE(lh), gio: !GL_IO | l: int(lh),
    d: DabArgs,
    tx: int,
    ty: int
): void = let
    // Silgi bos bolgede tile olusturmaz.
    val tile = (
        case+ d.mode of
        | DrawErase() => layer_find_tile(pf | l, tx, ty)
        | DrawPaint() => layer_get_or_create_tile(pf, gio | l, tx, ty)
    ): MpTile
in
    render_tile_dab(gio | tile, d)
end

fun dab_row{lh:int}{hy:int}{ty:int | ty <= hy + 1} .<hy+1-ty>. (
    pf: !LAYER_LIVE(lh), gio: !GL_IO | l: int(lh),
    d: DabArgs,
    hy: int(hy),
    tx: int,
    ty: int(ty)
): void =
    if ty <= hy then let
        val () = dab_tile(pf, gio | l, d, tx, ty)
    in
        dab_row(pf, gio | l, d, hy, tx, ty + 1)
    end else
        ()

fun dab_cols{lh:int}{hx,hy,ly:int}{tx:int | tx <= hx + 1} .<hx+1-tx>. (
    pf: !LAYER_LIVE(lh), gio: !GL_IO | l: int(lh),
    d: DabArgs,
    hx: int(hx),
    hy: int(hy),
    ly: int(ly),
    tx: int(tx)
): void =
    if tx <= hx then let
        val () =
            if ly <= hy + 1 then
                dab_row(pf, gio | l, d, hy, tx, ly)
            else
                ()
    in
        dab_cols(pf, gio | l, d, hx, hy, ly, tx + 1)
    end else
        ()

// Tile araligindaki her tile'a dab cizer. Katman kaniti disaridan odunc gelir (!LAYER_LIVE).
fun dab_on_tiles{lh:int}(
    pf: !LAYER_LIVE(lh), gio: !GL_IO | l: int(lh),
    d: DabArgs,
    min_tx: int,
    max_tx: int,
    min_ty: int,
    max_ty: int
): void = let
    val [lo_x:int] lx = airlock_int(min_tx)
    val [hi_x:int] hxv = airlock_int(max_tx)
    val [lo_y:int] ly = airlock_int(min_ty)
    val [hi_y:int] hyv = airlock_int(max_ty)
in
    if lx <= hxv + 1 then
        dab_cols(pf, gio | l, d, hxv, hyv, ly, lx)
    else
        ()
end

// Katmani odunc alip dab'i kapladigi tum tile'lara cizer; katman alinamazsa (yok / zaten odunc) cizim atlanir.
fn draw_dab_claimed(gio: !GL_IO | layer: MpLayer, d: DabArgs): void = let
    val @(min_tx, max_tx, min_ty, max_ty) = calc_tile_bounds(d.x, d.y, mode_radius(d.mode, d.radius))
    val (pf | ok, l) = layer_claim(layer)
in
    if ok then let
        prval Some_v(live) = pf
        val () = dab_on_tiles(live, gio | l, d, min_tx, max_tx, min_ty, max_ty)
        (* seen: layer_stash odunc alinan tutamacin aynisini dondurur; katman tgt.layer'da zaten kayitli *)
        val _ = layer_stash(live | l)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

// --- Dab cizimi: dogrudan tipli cagri (geri cagri/vtable yok) ---
// Donus her zaman 1'dir: dab islendi sayilir (katmansiz hedef ya da sifir yaricap no-op'tur, ret degil).
implement draw_dab_on(gio | tgt, x, y, radius, r, g, b, opaque, hardness, aspect, angle) = let
    val d: DabArgs = @{
        mode = tgt.mode,
        x = x,
        y = y,
        radius = radius,
        r = r,
        g = g,
        b = b,
        opaque = opaque,
        hardness = hardness,
        aspect = aspect,
        angle = angle
    }
    val () = if (tgt.layer >= 0) && (radius > 0.00001f) then draw_dab_claimed(gio | tgt.layer, d)
in
    1
end
