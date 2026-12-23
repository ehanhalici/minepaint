// src/canvas/dab_surface.dats
// DAB KABUGU (M008): her dab icin saf plan (canvas/dab_pure.dats dab_plan) bir kez hesaplanir; burada yalniz plandaki
// tile dikdortgeni gezilir, dab'in bloklari gecmise kaydedilir ve komut cizim ara katmanina verilir. Aritmetik ve
// karar yoktur (yalniz tile dongulerinin metrik adimi).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "canvas/mark_pure.sats"
staload "canvas/surface_target.sats"
staload "canvas/canvas_id.sats"
staload "canvas/layer_box.sats"
staload "canvas/layer_view.sats"
staload "canvas/dab_pure.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/history_pure.sats"
staload "canvas/past.sats"
staload "canvas/dab_surface.sats"

// Geri al halkasi en cok bir parca buyur: once isaret sayfasi, sonra pikselleri. Biri gelmezse defter degismez. Defterin
// piksellerden cok parca saymadigi donus tipindedir (i <= m).
fn undo_page{k,j:int | 1 <= k; k < UNDO_CHUNKS; k <= j; j <= UNDO_CHUNKS}(
    mio: !MEM_IO, gio: !GFX_IO | need: int(k + 1),
    h: !Hist(k) >> Hist(i),
    px: !GfxUndo(j) >> GfxUndo(m)
):<!exn,!ref,!wrt> #[i,m:int | 1 <= i; i <= m; m <= UNDO_CHUNKS] void = let
    val p = uint_try(mio | i2sz(MARK_N))
in
    if page_here(p) then
        (if gfx_undo_fit(mio, gio | px, need) then hist_grow(h, p) else arrayptr_free(p))
    else
        arrayptr_free(p)
end

fn undo_room{k,j:int | 1 <= k; k <= j; j <= UNDO_CHUNKS}(
    mio: !MEM_IO, gio: !GFX_IO | q: RoomAsk(k),
    h: !Hist(k) >> Hist(i),
    px: !GfxUndo(j) >> GfxUndo(m)
):<!exn,!ref,!wrt> #[i,m:int | 1 <= i; i <= m; m <= UNDO_CHUNKS] void =
    if q.want then undo_page(mio, gio | q.need, h, px) else ()

fn claim_save{k,j:int | 1 <= k; k <= j; j <= UNDO_CHUNKS}(
    gio: !GFX_IO | c: ClaimResult,
    h: !Hist(k),
    px: !GfxUndo(j),
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    case+ c.kind of
    | ClaimSkip() => ()
    | ClaimOverflow() => ()
    | ClaimSlot() => gfx_patch_save(gio | hist_patch_at(h, c.slot, 0), px, gfx)

// Blok bu vurusta ilk kez degisecekse (ClaimSlot) once-goruntusu kaydedilir; atlanmis / taskin blokta cizim yok. Geri al
// halkasi eldeki parcalarin sonuna dayandiysa once yenisi istenir; gelmezse halka o anda basa sarar: en eski degisikligin
// yerine yazilir, cizim surer.
fn claim_block(
    mio: !MEM_IO, gio: !GFX_IO | tile: TileIx,
    bx: BlockIx,
    by: BlockIx,
    hs: !Past,
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val+ @PAST(h, px) = hs
    val () = undo_room(mio, gio | hist_room(h, tile, bx, by), h, px)
    val () = claim_save(gio | hist_claim(h, tile, bx, by), h, px, gfx)
    prval () = fold@(hs)
in
    ()
end

// Bir blok satiri: bx = x .. hx (olcu BLOCKS_PER_SIDE - x).
fun claim_row{hx:nat | hx < BLOCKS_PER_SIDE}{x:nat | x <= BLOCKS_PER_SIDE} .<BLOCKS_PER_SIDE-x>. (
    mio: !MEM_IO, gio: !GFX_IO | tile: TileIx,
    hx: int(hx),
    x: int(x),
    by: BlockIx,
    hs: !Past,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if x <= hx then let
        val () = claim_block(mio, gio | tile, x, by, hs, gfx)
    in
        claim_row(mio, gio | tile, hx, x + 1, by, hs, gfx)
    end else
        ()

// Blok satirlari: by = y .. hy (olcu BLOCKS_PER_SIDE - y); her satirda bx0 .. hx.
fun claim_rows
    {hx,hy:nat | hx < BLOCKS_PER_SIDE; hy < BLOCKS_PER_SIDE}
    {y:nat | y <= BLOCKS_PER_SIDE}
    .<BLOCKS_PER_SIDE-y>.
(
    mio: !MEM_IO, gio: !GFX_IO | tile: TileIx,
    bx0: BlockIx,
    hx: int(hx),
    hy: int(hy),
    y: int(y),
    hs: !Past,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if y <= hy then let
        val () = claim_row(mio, gio | tile, hx, bx0, y, hs, gfx)
    in
        claim_rows(mio, gio | tile, bx0, hx, hy, y + 1, hs, gfx)
    end else
        ()

// Dab'in tile'da yazabilecegi bloklar (saf dab_blocks) gezilir; dab tile'a degmiyorsa (any = false) hicbiri alinmaz.
fn claim_dab_blocks(
    mio: !MEM_IO, gio: !GFX_IO | tile: TileIx,
    br: BlockRange,
    hs: !Past,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if br.any then
        claim_rows(mio, gio | tile, br.bx0, br.bx1, br.by1, br.by0, hs, gfx)
    else
        ()

// Silgi bos bolgede tile olusturmaz; tile bulunamazsa (silgide bos bolge / katman dolu) o tile atlanir. Tile'a yazmadan
// once dab'in bloklari gecmise kaydedilir (silgi ve boya ayni kanca).
fn dab_tile{lh:nat | lh < LAYER_CAP}(
    mio: !MEM_IO, gio: !GFX_IO | l: CanvasId(lh),
    cmd: DabCmd,
    tx: TileCoord,
    ty: TileCoord,
    la: !LayerArena,
    hs: !Past,
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val @(found, tile) = (
        case+ cmd.mode of
        | DrawErase() => layer_find_tile(l, tx, ty, la)
        | DrawPaint() => layer_get_or_create_tile(mio, gio | l, tx, ty, la, gfx)
    ): @(bool, TileIx)
in
    if found then let
        val br = dab_blocks(cmd, tx, ty)
        val () = claim_dab_blocks(mio, gio | tile, br, hs, gfx)
    in
        gfx_dab(gio | tile, tx, ty, cmd, br, gfx)
    end
end

// Bir tile sutunu: ty = ly .. hy (olcu hy + 1 - ty).
fun dab_row
    {lh:nat | lh < LAYER_CAP}
    {hy:int | hy <= TILE_COORD_MAX}
    {ty:int | ~TILE_COORD_MAX <= ty; ty <= hy + 1}
    .<hy+1-ty>.
(
    mio: !MEM_IO, gio: !GFX_IO | l: CanvasId(lh),
    cmd: DabCmd,
    hy: int(hy),
    tx: TileCoord,
    ty: int(ty),
    la: !LayerArena,
    hs: !Past,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if ty <= hy then let
        val () = dab_tile(mio, gio | l, cmd, tx, ty, la, hs, gfx)
    in
        dab_row(mio, gio | l, cmd, hy, tx, ty + 1, la, hs, gfx)
    end else
        ()

// Tile sutunlari: tx = lx .. hx (olcu hx + 1 - tx); her sutunda ly .. hy. ly <= hy tipte (TileSpan).
fun dab_cols
    {lh:nat | lh < LAYER_CAP}
    {hx,hy,ly:int | hx <= TILE_COORD_MAX; hy <= TILE_COORD_MAX; ~TILE_COORD_MAX <= ly; ly <= hy}
    {tx:int | ~TILE_COORD_MAX <= tx; tx <= hx + 1}
    .<hx+1-tx>.
(
    mio: !MEM_IO, gio: !GFX_IO | l: CanvasId(lh),
    cmd: DabCmd,
    hx: int(hx),
    hy: int(hy),
    ly: int(ly),
    tx: int(tx),
    la: !LayerArena,
    hs: !Past,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if tx <= hx then let
        val () = dab_row(mio, gio | l, cmd, hy, tx, ly, la, hs, gfx)
    in
        dab_cols(mio, gio | l, cmd, hx, hy, ly, tx + 1, la, hs, gfx)
    end else
        ()

// --- Dab cizimi: saf plan + yorumlayici (geri cagri/vtable yok) ---
implement draw_dab_on(mio, gio | tgt, d, la, hs, gfx) = let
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
                mio, gio | tgt.layer,
                plan.cmd,
                span.max_tx,
                span.max_ty,
                span.min_ty,
                span.min_tx,
                la,
                hs,
                gfx
            )
        end
end
