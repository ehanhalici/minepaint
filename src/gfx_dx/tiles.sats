// src/gfx_dx/tiles.sats
// Tile dokularinin yigini (`:<!wrt>`: yalniz kendi bellegi; COM cagrisi yoktur). Sayi k TIPTEDIR ve aygitin bagli nesne
// sayisina 3 k olarak girer: yigin bosaltilmadan aygit birakilamaz, bos yigindan alinamaz, k'dan otedeki tile okunamaz.
staload "canvas/layer_box.sats"
staload "gfx_dx/d3d.sats"

#define TILE_SIDE 1024
// Dokunun kendisi, okuma gorunumu ve cizim hedefi gorunumu.
vtypedef TileGpu(d:addr) = @{tex = Com(d, DkTex(TILE_SIDE, TILE_SIDE), 1), srv = Com(d, DkSrv, 1), rtv = Com(d, DkRtv, 1)}

datavtype TileSet(addr, int) =
    | {d,l:addr}{k:nat | k <= TILE_ARR} TILE_SET(d, k) of (
        array_v(TileGpu(d), l, k), array_v(TileGpu(d)?, l + k * sizeof(TileGpu(d)), TILE_ARR - k), mfree_gc_v(l) |
        ptr(l), int(k)
    )

fun tileset_new{d:addr}():<!wrt> TileSet(d, 0) = "ext#dx_tileset_new"
fun tileset_free{d:addr}(s: TileSet(d, 0)):<!wrt> void
fun tileset_count{d:addr}{k:int}(s: !TileSet(d, k)):<> [0 <= k; k <= TILE_ARR] int(k)
fun tileset_push{d:addr}{k:int | k < TILE_ARR}(s: !TileSet(d, k) >> TileSet(d, k + 1), t: TileGpu(d)):<!wrt> void
fun tileset_pop{d:addr}{k:pos}(s: !TileSet(d, k) >> TileSet(d, k - 1)):<!wrt> TileGpu(d)
// Tile i odunc alinir: back, tile'i yerine koyar.
fun tileset_at{d,l:addr}{k:int}{i:nat | i < k}(
    full: array_v(TileGpu(d), l, k) | p: ptr(l), i: int(i)
):<> [m:addr] (TileGpu(d) @ m, TileGpu(d) @ m -<lin,prf> array_v(TileGpu(d), l, k) | ptr(m))

// Tile tutamaci -> yigindaki yeri + 1 (0: kurulmadi).
typedef TileMark = natLte(TILE_ARR)
vtypedef TileMap = arrayptr(TileMark, TILE_ARR)
// i < 0: tile yok.
fun tile_seek{k:nat | k <= TILE_ARR}(m: !TileMap, t: TileIx, k: int(k)):<> [i:int | i < k] int(i)
fun tile_here{i:int}(i: int(i)):<> bool(i >= 0)
fun tile_made(m: TileMark):<> bool
fun tiles_room{d:addr}{k:int}(s: !TileSet(d, k)):<> [0 <= k; k <= TILE_ARR] bool(k < TILE_ARR)
