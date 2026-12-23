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
staload "gfx_cpu/spare_pure.sats"
staload "gfx_cpu/surf_pure.sats"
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
        short = false,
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

// --- Tile'lar ---
// Yer (tile ya da geri al parcasi) dizide kalir, gorunumu odunc alinir; bos yer (NULL) atlanir.
fn tile_dab(r: &GfxRec, t: TileIx, tx: TileCoord, ty: TileCoord, cmd: DabCmd, br: BlockRange):<!wrt> bool = let
    val (at, back | p) = cell_borrow(r.tiles, t)
    val ok = px_here(!p)
    val () = if ok then dab_tile(!p, tx, ty, cmd, br) else ()
    prval () = arrayptr_addback(back(at) | r.tiles)
in
    ok
end

fn cells_save{l,k:agez}{n,m:int | l == null || n == TILE_N; k == null || m == TILE_N}(
    px: !arrayptr(TilePixel, l, n),
    ch: !arrayptr(TilePixel, k, m),
    p: PatchInfo
):<!wrt> void =
    if px_here(px) then (if px_here(ch) then patch_save(px, ch, p) else ()) else ()

fn cells_swap{l,k:agez}{n,m:int | l == null || n == TILE_N; k == null || m == TILE_N}(
    px: !arrayptr(TilePixel, l, n),
    ch: !arrayptr(TilePixel, k, m),
    p: PatchInfo
):<!wrt> void =
    if px_here(px) then (if px_here(ch) then patch_swap(px, ch, p) else ()) else ()

fn tile_save(r: &GfxRec, p: PatchInfo):<!wrt> void = let
    val (at, back | pt) = cell_borrow(r.tiles, p.tile)
    val (au, backu | pu) = cell_borrow(r.undo, patch_chunk(p))
    val () = cells_save(!pt, !pu, p)
    prval () = arrayptr_addback(backu(au) | r.undo)
    prval () = arrayptr_addback(back(at) | r.tiles)
in
    ()
end

fn tile_swap(r: &GfxRec, p: PatchInfo):<!wrt> void = let
    val (at, back | pt) = cell_borrow(r.tiles, p.tile)
    val (au, backu | pu) = cell_borrow(r.undo, patch_chunk(p))
    val () = cells_swap(!pt, !pu, p)
    prval () = arrayptr_addback(backu(au) | r.undo)
    prval () = arrayptr_addback(back(at) | r.tiles)
in
    ()
end

fn cell_onto{l:agez}{n:int | l == null || n == TILE_N}(
    sf: !Surf,
    line: !LinePx,
    px: !arrayptr(TilePixel, l, n),
    m: TileMap,
    c: Clip
):<!wrt> void =
    if px_here(px) then let
        val+ @SURF(d, frame, _) = sf
        val () = tile_onto(frame, d, line, px, m, c)
        prval () = fold@(sf)
    in
        ()
    end else
        ()

fn tile_blend(r: &GfxRec, t: TileIx, m: TileMap, c: Clip):<!wrt> void = let
    val (at, back | p) = cell_borrow(r.tiles, t)
    val () = cell_onto(r.surf, r.line, !p, m, c)
    prval () = arrayptr_addback(back(at) | r.tiles)
in
    ()
end

fn tile_touch(r: &GfxRec, t: TileIx, br: BlockRange):<!wrt> void = let
    val old = arrayptr_get_at(r.dirt, t)
in
    arrayptr_set_at(r.dirt, t, blocks_join(old, br))
end

implement pool_dab(r, t, tx, ty, cmd, br) =
    if tile_dab(r, t, tx, ty, cmd, br) then tile_touch(r, t, br) else ()

implement pool_patch_save(r, p) = tile_save(r, p)

implement pool_patch_swap(r, p) = let
    val () = tile_swap(r, p)
in
    tile_touch(r, p.tile, @{any = true, bx0 = p.bx, bx1 = p.bx, by0 = p.by, by1 = p.by})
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
        val br = arrayptr_get_at(r.dirt, e.t)
        val () = arrayptr_set_at(r.dirt, e.t, blocks_none())
        val k = clip_meet(tile_clip(r.sc.view, e.q), dirty_clip(tile_map(r.sc.view, e.q.x0, e.q.y0), br))
    in
        dirty_ents(r, i + 1, n, clip_join(acc, k))
    end else
        acc

fn ent_onto(r: &GfxRec, e: DrawEnt, c: Clip):<!wrt> void =
    if clip_is_none(c) then () else tile_blend(r, e.t, tile_map(r.sc.view, e.q.x0, e.q.y0), c)

// Liste sirasiyla (ilk cizilen en altta) k dikdortgenine bindirilir.
fun onto_ents{n:nat | n <= TILE_ARR}{i:nat | i <= n} .<n-i>. (r: &GfxRec, i: int(i), n: int(n), k: Clip):<!wrt> void =
    if i < n then let
        val e = arrayptr_get_at(r.ents, i)
        val c = clip_meet(k, tile_clip(r.sc.view, e.q))
        val () = ent_onto(r, e, c)
    in
        onto_ents(r, i + 1, n, k)
    end else
        ()

fn compose_clip(r: &GfxRec, k: Clip):<!wrt> void = let
    val v = r.sc.view
    val+ @SURF(d, frame, _) = r.surf
    val () = rect_fill(frame, d, k, xpixel_of(v.bg_r, v.bg_g, v.bg_b))
    prval () = fold@(r.surf)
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

implement scene_ui(r, c) = let
    val+ @SURF(d, frame, dock) = r.surf
    val () = pen_cmd(frame, dock, d, r.sc.dockr, r.sc.pen, c)
    prval () = fold@(r.surf)
in
    ()
end

implement scene_dock_save(r, d) = let
    val k = clip_meet(r.sc.win, clip_of(px_of_int(d.px0), px_of_int(d.px1), 0, px_of_int(d.ph)))
    val () = r.sc.dockr := k
    val+ @SURF(d, frame, dock) = r.surf
    val () = rect_copy(dock, frame, d, k)
    prval () = fold@(r.surf)
in
    ()
end

implement scene_expose(r) = r.sc.force := true

implement scene_surf_is(r, d) = let
    val+ @SURF(e, _, _) = r.surf
    val same = dim_same(d, e)
    prval () = fold@(r.surf)
in
    same
end

// Yeni goruntuler sifirdir: butun pencere yeniden birlestirilir. Dock yedegi tasinir: pencere genisleyince soldaki dock'un
// yerlesimi (ve ui'nin onbellek anahtari) degismez, icerigi yeniden cizilmez.
implement scene_surf_put(r, d, frame, dock) = let
    // Kutu yerinde guncellenir: yeni kutu tahsis etmek gerekmez (T006).
    val+ @SURF(e, frame0, dock0) = r.surf
    val () = image_carry(dock, d, dock0, e, r.sc.dockr)
    val () = arrayptr_free(frame0)
    val () = arrayptr_free(dock0)
    val () = e := d
    val () = frame0 := frame
    val () = dock0 := dock
    prval () = fold@(r.surf)
    val () = r.sc.short := false
in
    r.sc.force := true
end

implement scene_surf_short(r) = let
    val told = r.sc.short
    val () = r.sc.short := true
in
    not(told)
end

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
