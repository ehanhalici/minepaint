// src/canvas/layer.dats
// Sonsuz katman: tile'lar arena dizilerinde tutulur (C bellegindeki bagli listeler yok). Bu dosya katman arenasinin
// sahibidir (assume, kanit uretimi, arena dizilerine yazma) ve CIZIM KABUGUDUR (M008): tile'i kurdurma ve gorunen
// tile'lari cizdirme. Pikseller cizim ara katmanindadir (gfx/gfx.sats, ayni TileIx ile). Karma/yoklama aritmetigi, tile
// olusturma karari ve tum cizim geometrisi saftir (canvas/tile_pure.dats).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/ret.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "sys/units.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/layer_view.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas_view.sats"

// Katman arenasi (G25: surec omurlu global yok): dogrusal kayit. LayerBox LayerArena'nin (layer_view.sats) temsilidir; disarida soyuttur. Katmanlar yok
// edilmez ve olusturma adimi yoktur: yuva c canvas c'nindir, arena kurulurken her yuva bos katmandir (tile sayisi 0).
vtypedef LayerRec = @{
    g_lcount = arrayptr(TileCount, LAYER_CAP),
    g_tx = arrayptr(TileCoord, TILE_ARR),
    g_ty = arrayptr(TileCoord, TILE_ARR),
    g_table = arrayptr(Entry, TABLE_ARR),
    g_focus = Focus
}

datavtype LayerBox =
    LAYER_BOX of (LayerRec)

// DEGISMEZ: katman l'nin tile'lari tile_newest(l, g_lcount[l], i) yuvalaridir; g_table karmasi bu yuvalari (tx, ty)
// koordinatlarina eslestirir (g_tx/g_ty ile tutarli) ve her birinin pikselleri gfx_tile_create ile kurulmustur. Alan
// tipleri bu iliskileri tasimaz (karma tutarliligi). INDIRGENEMEZ: saydam bir datavtype kurucusunu acardi ve baska bir
// modul tutarsiz karma ya da kurulmamis tile'larla LayerArena uydurabilirdi;
// kurucusu gizli tip ATS'te yalniz abstype + assume ile kurulur.
assume LayerArena = LayerBox

implement layer_arena_new() =
    LAYER_BOX(@{
        g_lcount = arrayptr_make_elt<TileCount>(i2sz(LAYER_CAP), 0),
        g_tx = arrayptr_make_elt<TileCoord>(i2sz(TILE_ARR), 0),
        g_ty = arrayptr_make_elt<TileCoord>(i2sz(TILE_ARR), 0),
        g_table = arrayptr_make_elt<Entry>(i2sz(TABLE_ARR), NO_ENTRY),
        g_focus = focus_none()
    })

// Yalniz defter birakilir; pikselleri cizim ara katmani birakir (gfx_free).
implement layer_arena_free(la) = let
    val+ ~LAYER_BOX(ls) = la
    val () = arrayptr_free(ls.g_lcount)
    val () = arrayptr_free(ls.g_tx)
    val () = arrayptr_free(ls.g_ty)
in
    arrayptr_free(ls.g_table)
end

// Yuva c = canvas c'nin katmani: katman islemleri canvas tutamacini alir, yuva indeksini canvas_index okur (ters yon,
// int'ten tutamac, yoktur).
fn find_tile(
    l: LIx,
    tx: TileCoord,
    ty: TileCoord,
    ls: &LayerRec
):<> [b:bool][t:nat | t < TILE_ARR; b || t == 0] @(bool(b), int(t)) =
    tile_lookup(ls.g_table, ls.g_tx, ls.g_ty, l, tx, ty)

implement layer_find_tile(c, tx, ty, la) = let
    val l = canvas_index(c)
    val+ @LAYER_BOX(ls) = la
    val r = find_tile(l, tx, ty, ls)
    prval () = fold@(la)
in
    r
end

// --- Tile olusturma ---
// Saf kararin devami: pikseller kurulduktan sonra tile kaydi, tablo yuvasi ve sayac yazilir.
fn commit_tile(
    l: LIx,
    plan: TileCreatePlan,
    tx: TileCoord,
    ty: TileCoord,
    ls: &LayerRec
):<!wrt> void = let
    val e = plan.tile
    val () = arrayptr_set_at(ls.g_tx, e, tx)
    val () = arrayptr_set_at(ls.g_ty, e, ty)
    val () = tile_commit_slot(ls.g_table, l, plan.slot, e)
in
    arrayptr_set_at(ls.g_lcount, l, plan.next_count)
end

// Saf karar -> piksellerin kurulmasi -> saf devam. Ret (katman dolu: MAX_TILES, tabloda bos yuva yok ya da arka ucun piksel bellegi dolu) ise tile
// olusturulmaz: @(false, 0) ("yok") doner ve dab o tile'a cizilmez (gorunur ret: cizim o bolgede durur). GFX_IO
// tasiyan bu yolda LOG_IO yoktur; ret loglanmaz.
fn create_tile(
    mio: !MEM_IO, gio: !GFX_IO | l: LIx,
    tx: TileCoord,
    ty: TileCoord,
    ls: &LayerRec,
    gfx: !Gfx
):<!exn,!ref,!wrt> [b:bool][t:nat | t < TILE_ARR; b || t == 0] @(bool(b), int(t)) = let
    val plan = tile_create_plan(ls.g_table, l, arrayptr_get_at(ls.g_lcount, l), tx, ty)
in
    if plan.ok then
        if gfx_tile_create(
            mio, gio | plan.tile, ring_need(ls.g_table, ls.g_tx, ls.g_ty, ls.g_focus, l, tx, ty), gfx
        ) then let
            val () = commit_tile(l, plan, tx, ty, ls)
            val tile = plan.tile
        in
            @(true, tile)
        end else
            @(false, 0)
    else
        @(false, 0)
end

// Ayni odakta is yoktur: degismez zaten saglanir.
fn focus_move(
    mio: !MEM_IO, gio: !GFX_IO | f: Focus,
    ls: &LayerRec,
    gfx: !Gfx
):<!exn,!ref,!wrt> FocusFate =
    if focus_same(f, ls.g_focus) then
        FocusKept()
    else if gfx_tile_reserve(mio, gio | ring_missing(ls.g_table, ls.g_tx, ls.g_ty, f), gfx) then let
        val () = ls.g_focus := f
    in
        FocusMoved()
    end else
        FocusRefused()

implement layer_focus(mio, gio | f, la, gfx) = let
    val+ @LAYER_BOX(ls) = la
    val r = focus_move(mio, gio | f, ls, gfx)
    prval () = fold@(la)
in
    r
end

implement layer_get_or_create_tile(mio, gio | c, tx, ty, la, gfx) = let
    val l = canvas_index(c)
    val+ @LAYER_BOX(ls) = la
    val r =
        (let
            val @(found, e) = find_tile(l, tx, ty, ls)
        in
            if found then
                @(true, e)
            else
                create_tile(mio, gio | l, tx, ty, ls, gfx)
        end)
    prval () = fold@(la)
in
    r
end

// --- Gorunur Tile'lari Ekrana Cizme ---
fn draw_one_tile(
    gio: !GFX_IO | e: TileIx,
    view: ViewRect,
    v: CanvasView,
    ls: &LayerRec,
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val @(visible, q) = tile_draw_plan(arrayptr_get_at(ls.g_tx, e), arrayptr_get_at(ls.g_ty, e), view)
in
    if visible then gfx_tile_draw(gio | e, q, v, gfx)
end

// Olcu n - i: n = katmandaki tile sayisi. En yeni tile once cizilir (sira saf tile_newest'te).
fun draw_tiles_from{n:nat | n <= MAX_TILES}{i:nat | i <= n} .<n-i>. (
    gio: !GFX_IO | l: LIx,
    i: int(i),
    n: int(n),
    view: ViewRect,
    v: CanvasView,
    ls: &LayerRec,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if i < n then let
        val () = draw_one_tile(gio | tile_newest(l, n, i), view, v, ls, gfx)
    in
        draw_tiles_from(gio | l, i + 1, n, view, v, ls, gfx)
    end else
        ()

implement layer_draw_tiles(gio | eq, c, view, v, la, gfx) = let
    val l = canvas_index(c)
    val+ @LAYER_BOX(ls) = la
    val n = arrayptr_get_at(ls.g_lcount, l)
    val r = (
        if ret_pos(n) then let
            // Tile on-carpilmis renk tutar (dab'lar BlendEq(ENC_PREMUL, TILE_ENC) ile yazilir: rgb <= a). Denklem tipte tile
            // kodlamasindan okur (cagiran BlendPremulOnto: ekran = tile + arka plan * (1 - a)); duz alfa denklemi rengi
            // ikinci kez a ile carpip yari saydam boyayi koyulastiriyordu.
            val () = gfx_tiles_begin(gio | eq, gfx)
            val () = draw_tiles_from(gio | l, 0, n, view, v, ls, gfx)
        in
            gfx_tiles_end(gio | gfx)
        end else
            ()
    )
    prval () = fold@(la)
in
    r
end
