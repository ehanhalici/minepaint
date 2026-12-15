// src/canvas/layer_view.sats
// Katman islemleri katmanin canvas tutamacini (CanvasId(l), l < LAYER_CAP; ayri katman tutamaci yok) ve
// `!LayerArena` alir: yuvalar sabittir (yuva c = canvas c'nin katmani), yok edilmez ve arena kurulurken hepsi bos katmandir; bu yuzden "yasiyor + alinmamis" calisma
// zamani denetimi, claim/stash bayragi ve LAYER_LIVE kaniti yoktur (ozel erisim dogrusal oduncten gelir). Katman
// havuzu, tile siniri ve tile tipleri (LAYER_CAP, MAX_TILES, TileCoord, TileIx) saf veri yuzu canvas/layer_box.sats'tadir; tile aritmetigi ve cizim geometrisi saf canvas/tile_pure.sats'tadir.

staload "gl/gl_io.sats"
staload "sys/units.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/canvas_id.sats"

// Katman arenasi (katman kayitlari + tile tablolari): dogrusal sahip (G25: surec omurlu global yok); canvas arenasi
// tutar, kapanista layer_arena_free serbest birakir. Temsili yalniz canvas/layer.dats'ta acik (assume).
absvtype LayerArena = ptr

fun layer_arena_new():<!wrt> LayerArena = "ext#layer_arena_new"
fun layer_arena_free(la: LayerArena):<!wrt> void = "ext#layer_arena_free"

fun layer_find_tile{l:nat | l < LAYER_CAP}(
    l: CanvasId(l),
    tx: TileCoord,
    ty: TileCoord,
    la: !LayerArena
):<> [b:bool][t:nat | t < TILE_ARR; b || t == 0] @(bool(b), int(t)) = "ext#layer_find_tile"
// Katman dolu (MAX_TILES) ise @(false, 0): tile olusturulmaz (karar saf: tile_pure.sats tile_create_plan).
fun layer_get_or_create_tile{l:nat | l < LAYER_CAP}(
    gio: !GL_IO | l: CanvasId(l),
    tx: TileCoord,
    ty: TileCoord,
    la: !LayerArena
):<!exn,!ref,!wrt> [b:bool][t:nat | t < TILE_ARR; b || t == 0] @(bool(b), int(t)) = "ext#layer_get_or_create_tile"
// Katmanin gorunen tile'larini o an bagli hedefe birlestirir. Karisim denklemi tile kodlamasindan (TILE_ENC,
// on-carpilmis) okur: kaynak kodlamasi baska olan denklem (or. duz alfa GL_SRC_ALPHA) verilemez (tip hatasi).
fun layer_draw_tiles{l:nat | l < LAYER_CAP}{d:int}(
    gio: !GL_IO | eq: BlendEq(TILE_ENC, d),
    l: CanvasId(l),
    view: ViewRect,
    la: !LayerArena
):<!exn,!ref,!wrt> void = "ext#layer_draw_tiles"

// Tile tabanli islemler katmana ihtiyac duymaz.
fun layer_bind_tile(
    gio: !GL_IO | tile: TileIx,
    la: !LayerArena
):<!exn,!ref,!wrt> void = "ext#layer_bind_tile"
fun layer_unbind_tile(gio: !GL_IO | ):<!exn,!ref,!wrt> void = "ext#layer_unbind_tile"

// Tile'in GL adlari @(doku, FBO) (geri al / yinele gecmisi tile bloklarini kopyalarken okur; GL cagrisi yok).
fun layer_tile_gl(tile: TileIx, la: !LayerArena):<> @(uint, uint) = "ext#layer_tile_gl"
