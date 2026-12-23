// src/gfx_cpu/scene_pure.dats
// SAF: CPU arka ucunun kare muhasebesi (scene_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "x11/image_box.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/dab_kern_pure.sats"
staload "gfx_cpu/patch_kern_pure.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_cpu/raster_pure.sats"
staload "gfx_state.sats"
staload "gfx_cpu/scene_pure.sats"

fn view_none():<> CanvasView =
    @{
        vx = 0,
        w = 0,
        h = 0,
        cam_x = 0.0f,
        cam_y = 0.0f,
        zoom = posf_lit(FL_1()),
        bg_r = 0.0f,
        bg_g = 0.0f,
        bg_b = 0.0f
    }

implement scene_none() =
    @{
        view = view_none(),
        seen = view_none(),
        n = 0,
        n_seen = 0,
        same = false,
        force = true,
        win = clip_none(),
        dmg = clip_none(),
        ui_old = clip_none(),
        dockr = clip_none(),
        pen = pen_none()
    }

implement ent_none() = let
    val z = @{ts = 0.0f, tt = 0.0f}: TexCoord
in
    @{t = 0, q = @{x0 = 0.0f, y0 = 0.0f, x1 = 0.0f, y1 = 0.0f, tex0 = z, tex1 = z}}
end

// --- Tile havuzu ---
implement pool_claim(r, t) = let
    val s = r.used
in
    if s < POOL_N then let
        val () = arrayptr_set_at(r.slot, t, s)
        val () = r.used := s + 1
    in
        true
    end else
        false
end

// Havuzun s. dizisi ile `hold` yer degistirir (iki isaretci; piksel kopyasi yok). Dizinin gorunumu ispatla ayrilip geri
// konur; prelude'un arrayptr bicimi bildirilmis ama gerceklenmemistir.
fn slot_exch(tiles: !TilePool, s: PoolIx, hold: &TilePx1024 >> TilePx1024):<!wrt> void = let
    val p = ptrcast(tiles)
    prval pf = arrayptr_takeout(tiles)
    val () = array_exch_at_gint<TilePx1024><intknd>(!p, s, hold)
    prval () = arrayptr_addback(pf | tiles)
in
    ()
end

// Yuva s'nin dizisi `hold` ile yer degistirerek odunc alinir ve geri konur. Tek odunc noktalari asagidaki dort islevdir.
fn slot_dab(r: &GfxRec, s: PoolIx, tx: TileCoord, ty: TileCoord, cmd: DabCmd, br: BlockRange):<!wrt> void = let
    val () = slot_exch(r.tiles, s, r.hold)
    val () = dab_tile(r.hold, tx, ty, cmd, br)
in
    slot_exch(r.tiles, s, r.hold)
end

fn slot_save(r: &GfxRec, s: PoolIx, p: PatchInfo):<!wrt> void = let
    val () = slot_exch(r.tiles, s, r.hold)
    val () = patch_save(r.hold, r.undo, p)
in
    slot_exch(r.tiles, s, r.hold)
end

fn slot_swap(r: &GfxRec, s: PoolIx, p: PatchInfo):<!wrt> void = let
    val () = slot_exch(r.tiles, s, r.hold)
    val () = patch_swap(r.hold, r.undo, p)
in
    slot_exch(r.tiles, s, r.hold)
end

fn slot_onto(r: &GfxRec, s: PoolIx, m: TileMap, c: Clip):<!wrt> void = let
    val () = slot_exch(r.tiles, s, r.hold)
    val () = tile_onto(r.frame, r.line, r.hold, m, c)
in
    slot_exch(r.tiles, s, r.hold)
end

fn slot_touch(r: &GfxRec, s: PoolIx, br: BlockRange):<!wrt> void = let
    val old = arrayptr_get_at(r.dirt, s)
in
    arrayptr_set_at(r.dirt, s, blocks_join(old, br))
end

implement pool_dab(r, t, tx, ty, cmd, br) = let
    val s = arrayptr_get_at(r.slot, t)
in
    if s >= 0 then let
        val () = slot_dab(r, s, tx, ty, cmd, br)
    in
        slot_touch(r, s, br)
    end else
        ()
end

implement pool_patch_save(r, p) = let
    val s = arrayptr_get_at(r.slot, p.tile)
in
    if s >= 0 then slot_save(r, s, p) else ()
end

implement pool_patch_swap(r, p) = let
    val s = arrayptr_get_at(r.slot, p.tile)
in
    if s >= 0 then let
        val () = slot_swap(r, s, p)
    in
        slot_touch(r, s, @{any = true, bx0 = p.bx, bx1 = p.bx, by0 = p.by, by1 = p.by})
    end else
        ()
end

// --- Kare ---
// Kayan alanlar `=` ile: NaN hic esit degildir (yeniden birlestirme; yanlis "ayni" yok).
fn view_same(a: CanvasView, b: CanvasView):<> bool =
    (a.vx = b.vx) * (a.w = b.w) * (a.h = b.h) * (a.cam_x = b.cam_x) * (a.cam_y = b.cam_y)
    * (nzf_val(a.zoom) = nzf_val(b.zoom)) * (a.bg_r = b.bg_r) * (a.bg_g = b.bg_g) * (a.bg_b = b.bg_b)

implement scene_open(r, v) = let
    val () = r.sc.view := v
    val () = r.sc.same := view_same(v, r.sc.seen)
in
    r.sc.n := 0
end

fn ent_same(a: DrawEnt, b: DrawEnt):<> bool =
    (a.t = b.t) * (a.q.x0 = b.q.x0) * (a.q.y0 = b.q.y0) * (a.q.x1 = b.q.x1) * (a.q.y1 = b.q.y1)

// Liste TILE_ARR tutamac tutar ve bir karede her tile en cok bir kez cizilir (canvas/layer.dats draw_tiles_from: i < n):
// dolu listeye ekleme olusmaz.
implement scene_tile(r, t, q) = let
    val n = r.sc.n
in
    if n < TILE_ARR then let
        val e = @{t = t, q = q}: DrawEnt
        val old = arrayptr_get_at(r.ents, n)
        val () = r.sc.same := r.sc.same * ent_same(e, old)
        val () = arrayptr_set_at(r.ents, n, e)
    in
        r.sc.n := n + 1
    end else
        ()
end

// Listedeki tile'larin kirli bloklarinin ekrandaki birlesimi; kirli isaretleri silinir.
fun dirty_ents{n:nat | n <= TILE_ARR}{i:nat | i <= n} .<n-i>. (r: &GfxRec, i: int(i), n: int(n), acc: Clip):<!wrt> Clip =
    if i < n then let
        val e = arrayptr_get_at(r.ents, i)
        val s = arrayptr_get_at(r.slot, e.t)
    in
        if s >= 0 then let
            val br = arrayptr_get_at(r.dirt, s)
            val () = arrayptr_set_at(r.dirt, s, blocks_none())
            val k = clip_meet(tile_clip(r.sc.view, e.q), dirty_clip(tile_map(r.sc.view, e.q.x0, e.q.y0), br))
        in
            dirty_ents(r, i + 1, n, clip_join(acc, k))
        end else
            dirty_ents(r, i + 1, n, acc)
    end else
        acc

fn ent_onto(r: &GfxRec, s: SlotE, e: DrawEnt, c: Clip):<!wrt> void =
    if s >= 0 then
        if clip_is_none(c) then () else slot_onto(r, s, tile_map(r.sc.view, e.q.x0, e.q.y0), c)
    else
        ()

// Liste sirasiyla (ilk cizilen en altta) k dikdortgenine bindirilir.
fun onto_ents{n:nat | n <= TILE_ARR}{i:nat | i <= n} .<n-i>. (r: &GfxRec, i: int(i), n: int(n), k: Clip):<!wrt> void =
    if i < n then let
        val e = arrayptr_get_at(r.ents, i)
        val s = arrayptr_get_at(r.slot, e.t)
        val c = clip_meet(k, tile_clip(r.sc.view, e.q))
        val () = ent_onto(r, s, e, c)
    in
        onto_ents(r, i + 1, n, k)
    end else
        ()

fn compose_clip(r: &GfxRec, k: Clip):<!wrt> void = let
    val v = r.sc.view
    val () = rect_fill(r.frame, k, xpixel_of(v.bg_r, v.bg_g, v.bg_b))
in
    onto_ents(r, 0, r.sc.n, k)
end

fn clip_same(a: Clip, b: Clip):<> bool = (a.x0 = b.x0) * (a.x1 = b.x1) * (a.y0 = b.y0) * (a.y1 = b.y1)

implement scene_compose(r, v) = let
    val win = clip_of(0, px_of_int(v.w), 0, px_of_int(v.h))
    val dirty = dirty_ents(r, 0, r.sc.n, clip_none())
    val keep = r.sc.same * (r.sc.n = r.sc.n_seen) * not(r.sc.force) * clip_same(win, r.sc.win)
    val dmg = (if keep then clip_meet(win, dirty) else win): Clip
    val () = compose_clip(r, dmg)
    val () = if clip_within(r.sc.ui_old, dmg) then () else compose_clip(r, clip_meet(win, r.sc.ui_old))
    val () = r.sc.seen := r.sc.view
    val () = r.sc.n_seen := r.sc.n
    val () = r.sc.win := win
    val () = r.sc.dmg := dmg
in
    r.sc.pen := pen_begin(v.scale, win)
end

implement scene_ui(r, c) = pen_cmd(r.frame, r.dock, r.sc.dockr, r.sc.pen, c)

implement scene_dock_save(r, d) = let
    val k = clip_meet(r.sc.win, clip_of(px_of_int(d.px0), px_of_int(d.px1), 0, px_of_int(d.ph)))
    val () = r.sc.dockr := k
in
    rect_copy(r.dock, r.frame, k)
end

implement scene_expose(r) = r.sc.force := true

implement scene_send(sc) = let
    val ui = clip_meet(sc.win, clip_join(sc.ui_old, sc.pen.touched))
in
    if clip_within(ui, sc.dmg) then @(sc.dmg, clip_none()) else @(sc.dmg, ui)
end

implement scene_sent(r, sent) = let
    val () = r.sc.ui_old := r.sc.pen.touched
in
    r.sc.force := not(sent)
end
