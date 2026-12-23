// src/gfx_cpu/spare_pure.sats
// SAF (`:<!wrt>`): ayrilmis ama henuz kullanilmamis tile'lar (hepsi saydam, yani birbirinin aynisi) ve tile yerleri.
// Yedek sayisi TIPTEDIR: Spare(k) tam k dolu dizi tutar; k = 0 iken alma, k = SPARE_N iken koyma derlenmez
// (tests/negative/spare_pop_empty.dats). Bellek isteyen kabuk cpu_store.dats'tir; burada tahsis yoktur (spare_new haric).
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "gfx_cpu/px.sats"

// En cok yedek: bir kare ve sekiz komsusu ile o an kurulacak tile (canvas/tile_pure.sats TileNeed).
#define SPARE_N TILE_NEED_MAX

datavtype Spare(int) =
    | {l:addr}{k:nat | k <= SPARE_N} SPARE(k) of (
        array_v(TilePx1024, l, k), array_v(TilePx1024?, l + k * sizeof(TilePx1024), SPARE_N - k), mfree_gc_v(l) |
        ptr(l), int(k)
    )
vtypedef SpareAny = [k:nat | k <= SPARE_N] Spare(k)

fun spare_new():<!wrt> Spare(0) = "ext#spare_new"
fun spare_free(s: SpareAny):<!wrt> void
fun spare_count{k:int}(s: !Spare(k)):<> int(k)
fun spare_push{k:nat | k < SPARE_N}(s: !Spare(k) >> Spare(k + 1), t: TilePx1024):<!wrt> void
fun spare_pop{k:pos | k <= SPARE_N}(s: !Spare(k) >> Spare(k - 1)):<!wrt> TilePx1024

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
