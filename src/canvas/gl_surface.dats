// src/canvas/gl_surface.dats
// GL KABUGU (M008): dab komutunun yorumlayicisi. Her dab icin saf plan (canvas/dab_pure.dats dab_plan) bir kez
// hesaplanir; burada yalniz katman odunc alinir, plandaki tile dikdortgeninin her tile'i icin GL durumu kurulur ve
// yelpazeler cizilir. Aritmetik ve karar yoktur (yalniz tile dongulerinin metrik adimi).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gl/gl_io.sats"
staload "canvas/surface_target.sats"
staload "canvas/canvas_id.sats"
staload "canvas/layer_box.sats"
staload "canvas/layer_view.sats"
staload "canvas/dab_pure.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/gl_surface.sats"

// Kip (DrawMode) karisim fonksiyonunu secer: silgi hedef alfayi oyar (GL_ZERO, 1 - src_a); boya on-carpilmis
// renkle ustune biner.
fn setup_blend(gio: !GL_IO | mode: DrawMode):<!exn,!ref,!wrt> void = let
    val () = glEnable(gio | GL_BLEND)
in
    case+ mode of
    | DrawErase() => glBlendFunc(gio | GL_ZERO, GL_ONE_MINUS_SRC_ALPHA)
    | DrawPaint() => glBlendFunc(gio | GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
end

fn color(gio: !GL_IO | c: Rgba):<!exn,!ref,!wrt> void = glColor4f(gio | c.r, c.g, c.b, c.a)

// Yelpazenin dis koseleri: i = 0 .. FAN_SEGMENTS (kose degeri saf fan_vertex'ten).
fun fan_ring{i:nat | i <= FAN_SEGMENTS + 1} .<FAN_SEGMENTS+1-i>. (
    gio: !GL_IO | radius: float,
    i: int(i)
):<!exn,!ref,!wrt> void =
    if i <= FAN_SEGMENTS then let
        val @(vx, vy) = fan_vertex(radius, i)
        val () = glVertex2f(gio | vx, vy)
    in
        fan_ring(gio | radius, i + 1)
    end else
        ()

fn draw_fan(gio: !GL_IO | fan: DabFan):<!exn,!ref,!wrt> void = let
    val () = glBegin(gio | GL_TRIANGLE_FAN)
    val () = color(gio | fan.inner)
    val () = glVertex2f(gio | 0.0f, 0.0f)
    val () = color(gio | fan.outer)
    val () = fan_ring(gio | fan.radius, 0)
in
    glEnd(gio | )
end

// Renk her yelpaze icinde (glBegin sonrasi) verilir; burada yalniz karisim kipi kurulur.
fn print_dot(gio: !GL_IO | cmd: DabCmd):<!exn,!ref,!wrt> void = let
    val () = setup_blend(gio | cmd.mode)
    val () = if cmd.hard then draw_fan(gio | cmd.hard_fan)
in
    draw_fan(gio | cmd.soft_fan)
end

fn apply_xform(gio: !GL_IO | xf: DabXform):<!exn,!ref,!wrt> void = let
    val () = glTranslatef(gio | xf.x, xf.y, 0.0f)
    val () = if xf.rotate then glRotatef(gio | xf.angle_deg, 0.0f, 0.0f, 1.0f)
in
    if xf.scale then glScalef(gio | xf.sx, xf.sy, 1.0f)
end

fn render_tile_dab(
    gio: !GL_IO | tile: TileIx,
    cmd: DabCmd,
    la: !LayerArena
):<!exn,!ref,!wrt> void = let
    val () = layer_bind_tile(gio | tile, la)
    val () = glDisable(gio | GL_TEXTURE_2D)
    val () = glDisable(gio | GL_DEPTH_TEST)
    val () = glPushMatrix(gio | )
    val () = apply_xform(gio | cmd.xform)
    val () = print_dot(gio | cmd)
    val () = glPopMatrix(gio | )
in
    layer_unbind_tile(gio | )
end

// Silgi bos bolgede tile olusturmaz; tile bulunamazsa (silgide bos bolge / katman dolu) o tile atlanir.
fn dab_tile{lh:nat | lh < LAYER_CAP}(
    gio: !GL_IO | l: CanvasId(lh),
    cmd: DabCmd,
    tx: TileCoord,
    ty: TileCoord,
    la: !LayerArena
):<!exn,!ref,!wrt> void = let
    val @(found, tile) = (
        case+ cmd.mode of
        | DrawErase() => layer_find_tile(l, tx, ty, la)
        | DrawPaint() => layer_get_or_create_tile(gio | l, tx, ty, la)
    ): @(bool, TileIx)
in
    if found then render_tile_dab(gio | tile, cmd, la)
end

// Bir tile sutunu: ty = ly .. hy (olcu hy + 1 - ty).
fun dab_row
    {lh:nat | lh < LAYER_CAP}
    {hy:int | hy <= TILE_COORD_MAX}
    {ty:int | ~TILE_COORD_MAX <= ty; ty <= hy + 1}
    .<hy+1-ty>.
(
    gio: !GL_IO | l: CanvasId(lh),
    cmd: DabCmd,
    hy: int(hy),
    tx: TileCoord,
    ty: int(ty),
    la: !LayerArena
):<!exn,!ref,!wrt> void =
    if ty <= hy then let
        val () = dab_tile(gio | l, cmd, tx, ty, la)
    in
        dab_row(gio | l, cmd, hy, tx, ty + 1, la)
    end else
        ()

// Tile sutunlari: tx = lx .. hx (olcu hx + 1 - tx); her sutunda ly .. hy. ly <= hy tipte (TileSpan).
fun dab_cols
    {lh:nat | lh < LAYER_CAP}
    {hx,hy,ly:int | hx <= TILE_COORD_MAX; hy <= TILE_COORD_MAX; ~TILE_COORD_MAX <= ly; ly <= hy}
    {tx:int | ~TILE_COORD_MAX <= tx; tx <= hx + 1}
    .<hx+1-tx>.
(
    gio: !GL_IO | l: CanvasId(lh),
    cmd: DabCmd,
    hx: int(hx),
    hy: int(hy),
    ly: int(ly),
    tx: int(tx),
    la: !LayerArena
):<!exn,!ref,!wrt> void =
    if tx <= hx then let
        val () = dab_row(gio | l, cmd, hy, tx, ly, la)
    in
        dab_cols(gio | l, cmd, hx, hy, ly, tx + 1, la)
    end else
        ()

// --- Dab cizimi: saf plan + yorumlayici (geri cagri/vtable yok) ---
implement draw_dab_on(gio | tgt, d, la) = let
    val plan = dab_plan(tgt, d)
in
    case+ plan.verdict of
    | DabRejected() => ()
    | DabNoop() => ()
    | DabDraw() => let
            val span = plan.span
        in
            // DabDraw yalniz hedef katmani etkinken (tgt.ready) uretilir; katman tutamaci tipte gecerli yuvadir.
            dab_cols(
                gio | tgt.layer,
                plan.cmd,
                span.max_tx,
                span.max_ty,
                span.min_ty,
                span.min_tx,
                la
            )
        end
end
