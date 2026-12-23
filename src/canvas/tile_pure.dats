// src/canvas/tile_pure.dats
// SAF (M008): tile indeks/karma/yoklama aritmetigi, tile olusturma karari ve tile cizim geometrisi
// (canvas/tile_pure.sats). Etki kaniti ve GL yoktur; float islem sirasi eski GL kabugundaki ifadelerle aynidir
// (tests/canvas altin GL izi bayt bayt ayni).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "canvas/layer_box.sats"
staload "sys/units.sats"
staload "canvas/tile_pure.sats"

// --- Tipli indeks hesaplari (carpan sabit: dogrusal, cozucu kanitlar) ---
implement tile_idx(l, i) = l * MAX_TILES + i

implement tile_newest(l, n, i) = tile_idx(l, n - 1 - i)

fn table_idx(l: LIx, s: SlotIx):<> Ix(TABLE_ARR) = l * TABLE_SIZE + s

// 2D tile koordinat karmasi. Koordinatlar tipte |t| <= TILE_COORD_MAX oldugundan kaydirilmis degerler
// [0, 2 * TILE_COORD_MAX] araligindadir ve ux * 1021 + uy < 2^31 (int tasmaz; bounded_int.hats cozucuyle kanitlar);
// `mod` sonucu tipte [0, TABLE_SIZE) araligindadir. Isaretsiz donusum ve daraltma yoktur.
fn tile_hash(tx: TileCoord, ty: TileCoord):<> SlotIx = let
    val ux = tx + TILE_COORD_MAX
    val uy = ty + TILE_COORD_MAX
in
    (ux * 1021 + uy) mod TABLE_SIZE
end

// Dogrusal yoklama: (h0 + i) mod TABLE_SIZE; h0, i < TABLE_SIZE oldugundan tek cikarma yeter.
fn probe_slot(h0: SlotIx, i: SlotIx):<> SlotIx = let
    val s = h0 + i
in
    if s >= TABLE_SIZE then s - TABLE_SIZE else s
end

// --- Acik adreslemeli arama: olcu TABLE_SIZE - i ---
fun probe_find{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (
    table: !arrayptr(Entry, TABLE_ARR),
    txs: !arrayptr(TileCoord, TILE_ARR),
    tys: !arrayptr(TileCoord, TILE_ARR),
    l: LIx,
    h0: SlotIx,
    tx: TileCoord,
    ty: TileCoord,
    i: int(i)
):<> Entry =
    if i < TABLE_SIZE then let
        val e = arrayptr_get_at(table, table_idx(l, probe_slot(h0, i)))
    in
        if e < 0 then
            NO_ENTRY
        else if (arrayptr_get_at(txs, e) = tx) && (arrayptr_get_at(tys, e) = ty) then
            e
        else
            probe_find(table, txs, tys, l, h0, tx, ty, i + 1)
    end else
        NO_ENTRY

implement tile_lookup(table, txs, tys, l, tx, ty) = let
    val e = probe_find(table, txs, tys, l, tile_hash(tx, ty), tx, ty, 0)
in
    if e >= 0 then @(true, e) else @(false, 0)
end

// Ilk bos yuva: @(bulundu_mu, yuva). Olcu TABLE_SIZE - i. Tablo en cok MAX_TILES (< TABLE_SIZE) girdi tutar,
// yani bos yuva her zaman vardir; yine de bulunamamasi durma degil tipli rettir (tile olusturulmaz).
fun probe_free{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (
    table: !arrayptr(Entry, TABLE_ARR),
    l: LIx,
    h0: SlotIx,
    i: int(i)
):<> [b:bool][s:nat | s < TABLE_SIZE; b || s == 0] @(bool(b), int(s)) =
    if i < TABLE_SIZE then let
        val s = probe_slot(h0, i)
    in
        if arrayptr_get_at(table, table_idx(l, s)) < 0 then
            @(true, s)
        else
            probe_free(table, l, h0, i + 1)
    end else
        @(false, 0)

implement tile_create_plan(table, l, n, tx, ty) =
    if n < MAX_TILES then let
        val @(found, s) = probe_free(table, l, tile_hash(tx, ty), 0)
    in
        @{ok = found, tile = tile_idx(l, n), slot = s, next_count = n + 1}
    end else
        @{ok = false, tile = 0, slot = 0, next_count = n}

// --- Yedek halka ---
implement focus_none() = @{known = false, l = 0, fx = 0, fy = 0}

implement focus_same(a, b) = (a.known = b.known) * (a.l = b.l) * (a.fx = b.fx) * (a.fy = b.fy)

// Halkanin i. yeri (satir satir; komsu c + d, d = -1, 0, 1) eksik mi: koordinat aralikta ve tile kurulmamis.
fn ring_lacks(
    table: !arrayptr(Entry, TABLE_ARR),
    txs: !arrayptr(TileCoord, TILE_ARR),
    tys: !arrayptr(TileCoord, TILE_ARR),
    f: Focus,
    i: natLt(RING_N)
):<> bool = let
    val tx = f.fx + (i mod 3 - 1)
    val ty = f.fy + (i / 3 - 1)
in
    if (~TILE_COORD_MAX <= tx) * (tx <= TILE_COORD_MAX) * (~TILE_COORD_MAX <= ty) * (ty <= TILE_COORD_MAX) then let
        val @(found, _) = tile_lookup(table, txs, tys, f.l, tx, ty)
    in
        not(found)
    end else
        false
end

fun ring_count{i:nat | i <= RING_N}{n:nat | n <= i} .<RING_N-i>. (
    table: !arrayptr(Entry, TABLE_ARR),
    txs: !arrayptr(TileCoord, TILE_ARR),
    tys: !arrayptr(TileCoord, TILE_ARR),
    f: Focus,
    i: int(i),
    n: int(n)
):<> RingCount =
    if i < RING_N then
        if ring_lacks(table, txs, tys, f, i) then
            ring_count(table, txs, tys, f, i + 1, n + 1)
        else
            ring_count(table, txs, tys, f, i + 1, n)
    else
        n

// Odak bilinmiyorsa halka bostur: sayim sondan baslar.
implement ring_missing(table, txs, tys, f) =
    if f.known then ring_count(table, txs, tys, f, 0, 0) else ring_count(table, txs, tys, f, RING_N, 0)

implement ring_has(f, l, tx, ty) =
    f.known * (f.l = l) * (~1 <= tx - f.fx) * (tx - f.fx <= 1) * (~1 <= ty - f.fy) * (ty - f.fy <= 1)

implement ring_need(table, txs, tys, f, l, tx, ty) = let
    val n = ring_missing(table, txs, tys, f)
in
    if ring_has(f, l, tx, ty) then bounded_max(n, 1) else n + 1
end

implement tile_commit_slot(table, l, s, e) = arrayptr_set_at(table, table_idx(l, s), e)

// --- Cizim geometrisi: tek cerceve (tile_frame); float islem sirasi eski ifadelerle ayni, sonuclar bit bit ayni ---
implement tile_frame(tx, ty) = let
    val ox = int2float_exact(tx) * 1024.0f
    val ty_f = int2float_exact(ty) * 1024.0f
in
    @{ox = ox, oy = ty_f + 1024.0f}
end

implement world_to_fbo(f, p) = @{fx = p.wx - f.ox, fy = f.oy - p.wy}

implement fbo_to_tex(q) = @{ts = q.fx * 0.0009765625f, tt = q.fy * 0.0009765625f}

// ust = oy - 1024 = ty*1024 kesin (iki islenen 1024'un kati, |.| <= 2^30 + 1024).
implement tile_ortho_of(tx, ty) = let
    val f = tile_frame(tx, ty)
in
    @{
        left = g0float2float_float_double(f.ox),
        right = g0float2float_float_double(f.ox + 1024.0f),
        bottom = g0float2float_float_double(f.oy),
        top = g0float2float_float_double(f.oy - 1024.0f)
    }
end

// Tile'in tam dunya dikdortgeni (tasirma yok: tile_pure.sats TileQuad) ve kose doku koordinatlari.
fn tile_rect(tx: TileCoord, ty: TileCoord):<> TileQuad = let
    val f = tile_frame(tx, ty)
    val x0 = f.ox
    val y0 = f.oy - 1024.0f
    val x1 = x0 + 1024.0f
    val y1 = f.oy
in
    @{
        x0 = x0,
        y0 = y0,
        x1 = x1,
        y1 = y1,
        tex0 = fbo_to_tex(world_to_fbo(f, @{wx = x0, wy = y0})),
        tex1 = fbo_to_tex(world_to_fbo(f, @{wx = x1, wy = y1}))
    }
end

fn rect_visible(r: TileQuad, v: ViewRect):<> bool =
    (r.x1 >= v.l) && (r.x0 <= v.r) && (r.y1 >= v.t) && (r.y0 <= v.b)

implement tile_draw_plan(tx, ty, view) = let
    val r = tile_rect(tx, ty)
in
    @(rect_visible(r, view), r)
end
