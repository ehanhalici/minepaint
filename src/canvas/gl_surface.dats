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
staload "sys/units.sats"
staload "canvas/dab_pure.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/history_pure.sats"
staload "canvas/gl_surface.sats"

// Karisim denkleminin GL carpanlari (kaynak, hedef): kurucu basina tek cift.
fn blend_factors{s,d:int}(eq: BlendEq(s, d)):<> @(int, int) =
    case+ eq of
    | BlendPremulOver() => @(GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
    | BlendEraseScale() => @(GL_ZERO, GL_ONE_MINUS_SRC_ALPHA)
    | BlendPremulOnto() => @(GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
    | BlendStraightOnto() => @(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)

implement gl_blend(gio | eq) = let
    val @(sf, df) = blend_factors(eq)
in
    glBlendFunc(gio | sf, df)
end

// Karisimi kurar: denklem tipte on-carpilmis kaynaktan (yelpaze rengi PremulRgba) on-carpilmis tile'a (TILE_ENC);
// kurucusu saf dab_blend'den (silgi BlendEraseScale, boya BlendPremulOver). Duz alfa denklemi buraya verilemez.
fn setup_blend(gio: !GL_IO | eq: BlendEq(ENC_PREMUL, TILE_ENC)):<!exn,!ref,!wrt> void = let
    val () = glEnable(gio | GL_BLEND)
in
    gl_blend(gio | eq)
end

fn color(gio: !GL_IO | c: PremulRgba):<!exn,!ref,!wrt> void = glColor4f(gio | c.pr, c.pg, c.pb, c.pa)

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
    val () = setup_blend(gio | dab_blend(cmd.mode))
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

// --- Geri al gecmisi: on-goruntu (before-image) ---
// 64x64 blogu src_fbo'dan dst_tex'e kopyalar (okuma FBO'su + hedef doku baglanir, kopya, baglamalar 0'a doner).
implement gl_copy_block(gio | src_fbo, dst_tex, dx, dy, sx, sy) = let
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, src_fbo)
    val () = glBindTexture(gio | GL_TEXTURE_2D, dst_tex)
    val () = glCopyTexSubImage2D(gio | GL_TEXTURE_2D, 0, dx, dy, sx, sy, 64, 64)
    val () = glBindTexture(gio | GL_TEXTURE_2D, 0u)
in
    glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
end

// Yama (ClaimSlot) bilgisi saf hist_patch_at'tendir (atlas konumu, tile piksel kosesi); blok atlas yuvasina kopyalanir.
fn save_block(gio: !GL_IO | tile_fbo: uint, hg: HistGl, p: PatchInfo):<!exn,!ref,!wrt> void =
    gl_copy_block(gio | tile_fbo, hist_gl_tex(hg, p.atlas), p.ax, p.ay, p.px, p.py)

// Blok bu vurusta ilk kez degisecekse (ClaimSlot) once-goruntusu kaydedilir; atlanmis / taskin blokta GL yok.
fn claim_block(
    gio: !GL_IO | tile: TileIx,
    tile_fbo: uint,
    bx: BlockIx,
    by: BlockIx,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> void = let
    val c = hist_claim(hs, tile, bx, by)
in
    case+ c.kind of
    | ClaimSkip() => ()
    | ClaimOverflow() => ()
    | ClaimSlot() => save_block(gio | tile_fbo, hg, hist_patch_at(hs, c.slot, 0))
end

// Bir blok satiri: bx = x .. hx (olcu BLOCKS_PER_SIDE - x).
fun claim_row{hx:nat | hx < BLOCKS_PER_SIDE}{x:nat | x <= BLOCKS_PER_SIDE} .<BLOCKS_PER_SIDE-x>. (
    gio: !GL_IO | tile: TileIx,
    tile_fbo: uint,
    hx: int(hx),
    x: int(x),
    by: BlockIx,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> void =
    if x <= hx then let
        val () = claim_block(gio | tile, tile_fbo, x, by, hs, hg)
    in
        claim_row(gio | tile, tile_fbo, hx, x + 1, by, hs, hg)
    end else
        ()

// Blok satirlari: by = y .. hy (olcu BLOCKS_PER_SIDE - y); her satirda bx0 .. hx.
fun claim_rows
    {hx,hy:nat | hx < BLOCKS_PER_SIDE; hy < BLOCKS_PER_SIDE}
    {y:nat | y <= BLOCKS_PER_SIDE}
    .<BLOCKS_PER_SIDE-y>.
(
    gio: !GL_IO | tile: TileIx,
    tile_fbo: uint,
    bx0: BlockIx,
    hx: int(hx),
    hy: int(hy),
    y: int(y),
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> void =
    if y <= hy then let
        val () = claim_row(gio | tile, tile_fbo, hx, bx0, y, hs, hg)
    in
        claim_rows(gio | tile, tile_fbo, bx0, hx, hy, y + 1, hs, hg)
    end else
        ()

// Dab'in tile'da yazabilecegi bloklar (saf dab_blocks) gezilir; dab tile'a degmiyorsa (any = false) hicbiri alinmaz.
fn claim_dab_blocks(
    gio: !GL_IO | tile: TileIx,
    br: BlockRange,
    hs: !Hist,
    hg: HistGl,
    la: !LayerArena
):<!exn,!ref,!wrt> void =
    if br.any then let
        val @(tile_tex, tile_fbo) = layer_tile_gl(tile, la)
    in
        claim_rows(gio | tile, tile_fbo, br.bx0, br.bx1, br.by1, br.by0, hs, hg)
    end else
        ()

// Silgi bos bolgede tile olusturmaz; tile bulunamazsa (silgide bos bolge / katman dolu) o tile atlanir. Tile'a yazmadan
// once dab'in bloklari gecmise kaydedilir (silgi ve boya ayni kanca).
fn dab_tile{lh:nat | lh < LAYER_CAP}(
    gio: !GL_IO | l: CanvasId(lh),
    cmd: DabCmd,
    tx: TileCoord,
    ty: TileCoord,
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> void = let
    val @(found, tile) = (
        case+ cmd.mode of
        | DrawErase() => layer_find_tile(l, tx, ty, la)
        | DrawPaint() => layer_get_or_create_tile(gio | l, tx, ty, la)
    ): @(bool, TileIx)
in
    if found then let
        val () = claim_dab_blocks(gio | tile, dab_blocks(cmd, tx, ty), hs, hg, la)
    in
        render_tile_dab(gio | tile, cmd, la)
    end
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
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> void =
    if ty <= hy then let
        val () = dab_tile(gio | l, cmd, tx, ty, la, hs, hg)
    in
        dab_row(gio | l, cmd, hy, tx, ty + 1, la, hs, hg)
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
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> void =
    if tx <= hx then let
        val () = dab_row(gio | l, cmd, hy, tx, ly, la, hs, hg)
    in
        dab_cols(gio | l, cmd, hx, hy, ly, tx + 1, la, hs, hg)
    end else
        ()

// --- Dab cizimi: saf plan + yorumlayici (geri cagri/vtable yok) ---
implement draw_dab_on(gio | tgt, d, la, hs, hg) = let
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
                la,
                hs,
                hg
            )
        end
end
