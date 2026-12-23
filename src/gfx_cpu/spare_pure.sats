// src/gfx_cpu/spare_pure.sats
// SAF (`:<!wrt>`): tile boyunda piksel dizilerinin yiginlari ve tile yerleri. Iki yigin vardir: ayrilmis ama henuz
// kullanilmamis tile'lar (Spare; hepsi saydam, yani birbirinin aynisi) ve geri al parcalari (gfx_state.sats UndoPx). Kapasite c ve
// sayi k TIPTEDIR (c <= UNDO_CHUNKS): Tiles(c, k) tam k dolu dizi tutar; k = 0 iken alma, k = c iken koyma ve i >= k olan diziye erisim derlenmez
// (tests/negative/spare_pop_empty.dats, undo_chunk_missing.dats). Bellek isteyen kabuk cpu_store.dats'tir; burada tahsis yoktur
// (tiles_new haric).
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "gfx_cpu/px.sats"

datavtype Tiles(int, int) =
    | {l:addr}{c:nat | c <= UNDO_CHUNKS}{k:nat | k <= c} TILES(c, k) of (
        array_v(TilePx1024, l, k), array_v(TilePx1024?, l + k * sizeof(TilePx1024), c - k), mfree_gc_v(l) |
        ptr(l), int(k)
    )

// En cok yedek: bir kare ve sekiz komsusu ile o an kurulacak tile (canvas/tile_pure.sats TileNeed).
#define SPARE_N TILE_NEED_MAX
vtypedef Spare(k:int) = Tiles(SPARE_N, k)
vtypedef SpareAny = [k:nat | k <= SPARE_N] Spare(k)

fun tiles_new{c:nat | c <= UNDO_CHUNKS}(c: int(c)):<!wrt> Tiles(c, 0) = "ext#tiles_new"
fun tiles_free{c,k:nat | k <= c; c <= UNDO_CHUNKS}(s: Tiles(c, k)):<!wrt> void
fun tiles_count{c,k:int}(s: !Tiles(c, k)):<> [0 <= k; k <= c; c <= UNDO_CHUNKS] int(k)
// En az n dizi var mi.
fun tiles_have{c,k,n:int}(s: !Tiles(c, k), n: int(n)):<> [0 <= k; k <= c; c <= UNDO_CHUNKS] bool(k >= n)
fun tiles_push{c,k:int | k < c}(s: !Tiles(c, k) >> Tiles(c, k + 1), t: TilePx1024):<!wrt> void
fun tiles_pop{c:int}{k:pos}(s: !Tiles(c, k) >> Tiles(c, k - 1)):<!wrt> TilePx1024
// Dizi i odunc alinir: back, diziyi yerine koyar.
fun tiles_at{l:addr}{k:int}{i:nat | i < k}(
    full: array_v(TilePx1024, l, k) | p: ptr(l), i: int(i)
):<> [m:addr] (TilePx1024 @ m, TilePx1024 @ m -<lin,prf> array_v(TilePx1024, l, k) | ptr(m))

// --- Tile yerleri ---
// Yer dolu mu: true ise dizi TILE_N ogelidir (tipte).
fun px_here{a:t@ype}{l:addr}{m:int}(p: !arrayptr(a, l, m)):<> bool(l > null)
// Yerler bir tile yeri dizisidir (mem.sats cells_calloc). borrow: yer dizide kalir, gorunumu (at) odunc alinir ve back ile
// geri verilmeden dizi kullanilamaz; put: yer dolar, eskisi birakilir.
fun cells_free{n:nat | n <= TILE_ARR}(cs: arrayptr(TileCell, n), n: int(n)):<!wrt> void
fun cell_borrow{l:addr}{n:int}{i:nat | i < n}(
    cs: !arrayptr(TileCell, l, n) >> arrayptrout(TileCell?, l, n),
    i: int(i)
):<> [m:addr] (TileCell @ m, TileCell @ m -<lin,prf> array_v(TileCell, l, n) | ptr(m))
fun cell_put{n:int}(cs: !arrayptr(TileCell, n), i: natLt(n), x: TileCell):<!wrt> void
